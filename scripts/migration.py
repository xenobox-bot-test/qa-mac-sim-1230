import json, os, plistlib, subprocess, sys, time

HOME = os.path.expanduser("~/Library/Developer/CoreSimulator/Devices")
PART = sys.argv[1]


def simctl(*args, limit=600):
    began = time.time()
    ran = subprocess.run(["xcrun", "simctl", *args], capture_output=True, text=True, timeout=limit)
    return ran.returncode, (ran.stdout + ran.stderr).strip(), round(time.time() - began, 1)


def record(udid):
    path = f"{HOME}/{udid}/data/Library/Preferences/com.apple.migration.plist"
    if not os.path.exists(path):
        return {"record": "missing"}
    with open(path, "rb") as file:
        saved = plistlib.load(file)
    last = saved.get("DMLastMigrationResults", {})
    return {"success": last.get("success"), "build": last.get("buildVersion"), "saved_keys": sorted(saved), "last": last}


def brief(saved):
    text = json.dumps(saved, default=str)
    return text[:6000]


def show(tag, udid):
    print("RECORD", tag, udid, brief(record(udid)), flush=True)


def boot(tag, udid):
    code, said, secs = simctl("bootstatus", udid, "-b")
    print("BOOT", tag, "exit", code, "secs", secs, " | ".join(said.splitlines()[-2:]), flush=True)
    code, said, secs = simctl("spawn", udid, "launchctl", "list")
    print("SPAWN", tag, "exit", code, "secs", secs, flush=True)
    simctl("shutdown", udid)
    show(tag, udid)


def lasting(tag, name, runtime):
    code, udid, _ = simctl("create", "probe " + tag, name, runtime)
    print("CREATE", tag, code, udid[-200:], flush=True)
    if code:
        return
    boot(tag + "-first", udid)
    boot(tag + "-second", udid)
    path = f"{HOME}/{udid}/data/Library/Preferences/com.apple.migration.plist"
    if record(udid).get("success") is False:
        subprocess.run(["plutil", "-replace", "DMLastMigrationResults.success", "-bool", "true", path], check=True)
        boot(tag + "-marked", udid)
    simctl("delete", udid)


listed = json.loads(simctl("list", "devices", "available", "-j")[1])["devices"]
runtimes = sorted(key for key in listed if ".iOS-" in key)
print(subprocess.run("sw_vers; xcodebuild -version; sysctl -n hw.ncpu hw.memsize", shell=True, capture_output=True, text=True).stdout, flush=True)
if PART == "old":
    for runtime in runtimes:
        for device in listed[runtime]:
            saved = record(device["udid"])
            print("IMAGE", runtime.split(".")[-1], device["name"], device["state"], saved.get("record"), saved.get("success"), saved.get("build"), saved.get("saved_keys"), flush=True)
    old = next(key for key in runtimes if key.endswith("iOS-26-5"))
    lasting("17-old", "iPhone 17", old)
    lasting("air-old", "iPhone Air", old)
else:
    new = next(key for key in runtimes if key.endswith("iOS-27-2"))
    lasting("17-new", "iPhone 17", new)
    lasting("air-new", "iPhone Air", new)
    duo = [key for key in runtimes if any("Duo" in device["name"] for device in listed[key])]
    lasting("duo", "iPhone Duo", duo[-1] if duo else new)
