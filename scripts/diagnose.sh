#!/bin/bash
set -uo pipefail
echo "compile cache mode: $(cat "$HOME/.xeno-ci/xcode-cache" 2>/dev/null || echo none)"
XCTESTRUN=$(ls build/Build/Products/*.xctestrun | head -1)
python3 - "$UDID" "$XCTESTRUN" <<'PY'
import json, os, signal, subprocess, sys, time
udid, run = sys.argv[1:]
def table():
    rows = {}
    for line in subprocess.run(["ps", "-Awwo", "pid=,ppid=,state=,time=,command="], capture_output=True, text=True).stdout.splitlines():
        p = line.split(None, 4)
        if len(p) == 5: rows[int(p[0])] = (int(p[1]), p[2], p[3], p[4])
    return rows
def under(rows, root):
    out, more = [root], True
    while more:
        new = [p for p, r in rows.items() if r[0] in out and p not in out]
        out += new; more = bool(new)
    return out
def go(name, test, hold):
    bundle = f"out/{name}.xcresult"
    log = open(f"out/{name}.log", "w")
    began = time.time()
    x = subprocess.Popen(["/usr/bin/xcodebuild", "test-without-building", "-xctestrun", run, "-destination", f"id={udid}", "-only-testing", f"ProbeUITests/ProbeUITests/{test}", "-resultBundlePath", bundle], stdout=log, stderr=subprocess.STDOUT)
    seen = stopped = ended = None; shown = set()
    while x.poll() is None:
        rows = table(); mine = under(rows, x.pid)
        found = [p for p in mine if p != x.pid and "simctl" in rows[p][3] and " diagnose" in rows[p][3]]
        t = round(time.time() - began, 1)
        for p in mine[1:]:
            if p not in shown: shown.add(p); print(f"{name} {t} child {p} of {rows[p][0]}: {rows[p][3][:300]}", flush=True)
        if found and seen is None:
            seen = t
            if hold:
                for p in under(rows, found[0]):
                    try: os.kill(p, signal.SIGSTOP)
                    except ProcessLookupError: pass
                stopped = t; print(f"{name} {t} held", flush=True)
        if stopped and not ended and t - stopped >= 60:
            tree = [q for f in found for q in under(rows, f)]
            for s in (signal.SIGTERM, signal.SIGCONT):
                for p in tree:
                    try: os.kill(p, s)
                    except ProcessLookupError: pass
            ended = t; print(f"{name} {t} ended {tree}", flush=True)
        if t > 1000: x.kill()
        time.sleep(1)
    summary = subprocess.run(["xcrun", "xcresulttool", "get", "test-results", "summary", "--path", bundle], capture_output=True, text=True)
    s = json.loads(summary.stdout) if summary.returncode == 0 else {}
    print(f"RESULT {name} exit={x.returncode} secs={time.time() - began:.1f} diagnose_seen={seen} ended={ended} xcresult_rc={summary.returncode} result={s.get('result')} passed={s.get('passedTests')} failed={s.get('failedTests')}", flush=True)
    for line in open(f"out/{name}.log"):
        if "iagnos" in line or "** TEST" in line: print(f"{name} log: {line.strip()[:300]}", flush=True)
go("fails-untouched", "testFails", False)
go("fails-held", "testFails", True)
go("warning-held", "testRuntimeWarning", True)
PY
