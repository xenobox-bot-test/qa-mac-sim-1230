import json, os, sys, urllib.error, urllib.request
from typing import Any

API = "https://xenobox.dev/api"
REPO = os.environ["GITHUB_REPOSITORY"]
hidden, failed = [], []


def request(method, url, token="", body=None) -> tuple[int, Any]:
    headers = {"user-agent": "batch10-proof", "accept": "application/json, text/event-stream"}
    if token:
        headers["authorization"] = "Bearer " + token
    data = None
    if body is not None:
        headers["content-type"] = "application/json"
        data = json.dumps(body).encode()
    answer: Any
    try:
        answer = urllib.request.urlopen(urllib.request.Request(url, data, headers, method=method), timeout=60)
    except urllib.error.HTTPError as error:
        answer = error
    text = answer.read().decode("utf-8", "replace")
    try:
        return answer.status, json.loads(text)
    except ValueError:
        return answer.status, text


def hide(value):
    hidden.append(value)
    print("::add-mask::" + value, flush=True)


def check(name, status, body, passed, limit=2500):
    if not passed:
        failed.append(name)
    text = body if isinstance(body, str) else json.dumps(body, ensure_ascii=False)
    for value in hidden:
        text = text.replace(value, "[masked]")
    print(json.dumps({"check": name, "status": status, "pass": bool(passed), "body": text.replace("##[", "# #[")[:limit]}, ensure_ascii=False), flush=True)


def tool(token, name, arguments):
    return request("POST", API + "/v1/mcp", token, {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": name, "arguments": arguments}})


url = os.environ["ACTIONS_ID_TOKEN_REQUEST_URL"] + "&audience=xenoci-box"
proof = request("GET", url, os.environ["ACTIONS_ID_TOKEN_REQUEST_TOKEN"])[1]["value"]
hide(proof)
status, body = request("POST", API + "/v1/ci/oidc", body={"token": proof, "scope": "read"})
if isinstance(body, dict) and body.get("token"):
    hide(body["token"])
check("exchange", status, body, status == 200 and body.get("scope") == "read")
if status != 200:
    sys.exit(1)
token = body["token"]
status, body = request("GET", API + "/v1/ci/jobs", token)
mine = [job for job in body["data"] if job.get("workflow") == os.environ["GITHUB_WORKFLOW"] and str(job.get("job_name")).startswith(os.environ["KIND"] + " ")]
check("jobs of this workflow", status, [{k: job.get(k) for k in ("id", "job_name", "conclusion", "started_at", "url")} for job in mine], len(mine) == 3, 6000)
for job in mine:
    name = job["job_name"]
    status, body = tool(token, "why", {"job": job["id"]})
    text = json.dumps(body, ensure_ascii=False)
    wanted = "homebrew_tap_untrusted" if name.startswith("tap") else "artifact_download_failed"
    check("mcp why " + name + " " + job["id"], status, body, status == 200 and wanted in text and (not name.startswith("tap") or "acme/probe-one" in text), 6000)
    status, body = tool(token, "logs", {"job": job["id"]})
    check("mcp logs " + name, status, body, status == 200 and isinstance(body, dict) and not body.get("result", {}).get("isError"), 300)
status, body = tool(token, "storage_delete", {"ids": ["disk_batch10_none"]})
check("mcp storage_delete refused", status, body, status == 403)
status, body = request("DELETE", API + "/v1/storage/disk_batch10_none", token, {})
check("http storage delete refused", status, body, status == 403)
status, body = request("DELETE", API + "/v1/auth/token", token)
check("token removed", status, body, status in (200, 204))
status, body = request("GET", API + "/v1/ci/jobs", token)
check("removed token refused", status, body, status == 401)
print(json.dumps({"failed": failed}))
sys.exit(1 if failed else 0)
