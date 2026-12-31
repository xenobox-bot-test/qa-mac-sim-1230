import json, os, re, sys, urllib.error, urllib.request
from typing import Any

API = "https://xenobox.dev/api"
EVENT = os.environ["GITHUB_EVENT_NAME"]
OWN, OTHER = os.environ["OWN_JOB"], os.environ["OTHER_JOB"]
MONEY = re.compile(r"usd|cents|amount|billing|refund|charge|price|cost|wallet|credit|balance", re.I)
secrets, failed = [], []


def request(method, url, token="", body=None) -> tuple[int, Any]:
    headers = {"user-agent": "oidc-bounds-check", "accept": "application/json, text/event-stream"}
    if token:
        headers["authorization"] = "Bearer " + token
    data = None
    if body is not None:
        headers["content-type"] = "application/json"
        data = json.dumps(body).encode()
    try:
        answer = urllib.request.urlopen(urllib.request.Request(url, data, headers, method=method), timeout=60)
    except urllib.error.HTTPError as error:
        answer = error
    text = answer.read().decode("utf-8", "replace")
    try:
        return answer.status, json.loads(text)
    except ValueError:
        return answer.status, text


def hide(secret):
    secrets.append(secret)
    print("::add-mask::" + secret, flush=True)


def shown(body, limit):
    text = body if isinstance(body, str) else json.dumps(body, ensure_ascii=False)
    for secret in secrets:
        text = text.replace(secret, "[masked]")
    return text[:limit]


def money_keys(value, path=""):
    if isinstance(value, dict):
        for key, inner in value.items():
            if MONEY.search(key):
                yield path + "." + key + "=" + json.dumps(inner)[:60]
            yield from money_keys(inner, path + "." + key)
    elif isinstance(value, list):
        for index, inner in enumerate(value):
            yield from money_keys(inner, path + "[" + str(index) + "]")


def check(name, status, body, passed, limit=500):
    if not passed:
        failed.append(name)
    print(json.dumps({"check": name, "status": status, "pass": bool(passed), "body": shown(body, limit)}, ensure_ascii=False), flush=True)


def code(body):
    return body.get("error", {}).get("code") if isinstance(body, dict) else None


def proof():
    url = os.environ["ACTIONS_ID_TOKEN_REQUEST_URL"] + "&audience=xenoci-box"
    value = request("GET", url, os.environ["ACTIONS_ID_TOKEN_REQUEST_TOKEN"])[1]["value"]
    hide(value)
    return value


def tool(token, name, arguments):
    return request("POST", API + "/v1/mcp", token, {"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": name, "arguments": arguments}})


print(json.dumps({"repository": os.environ["GITHUB_REPOSITORY"], "event": EVENT, "ref": os.environ["GITHUB_REF"], "own": OWN, "other": OTHER}))
status, body = request("POST", API + "/v1/ci/oidc", body={"token": proof(), "scope": "read"})
if isinstance(body, dict) and body.get("token"):
    hide(body["token"])

if EVENT == "pull_request":
    check("4 pull_request exchange refused", status, body, status == 403 and code(body) == "event_refused" and "token" not in body)
    sys.exit(1 if failed else 0)

check("1 exchange", status, body, status == 200 and body.get("scope") == "read")
if status != 200:
    sys.exit(1)
token = body["token"]

for name, method, path in [("list", "GET", "/v1/ci/jobs"), ("debug", "GET", "/v1/ci/jobs/" + OWN + "/debug"), ("explain", "POST", "/v1/ci/jobs/" + OWN + "/explain"), ("logs", "GET", "/v1/ci/jobs/" + OWN + "/logs")]:
    status, body = request(method, API + path, token)
    keys = list(money_keys(body))
    check("1 own " + name, status, body, status == 200 and bool(body), 400)
    check("1 own " + name + " money fields", status, keys[:20], all(key.endswith("=null") for key in keys))
    if name == "list":
        repos = sorted({str(job.get("repo")) for job in body["data"]})
        ids = {job.get("id") for job in body["data"]}
        check("1 list holds only this repository", status, {"repos": repos, "jobs": len(ids)}, repos == [os.environ["GITHUB_REPOSITORY"].lower()] or repos == [os.environ["GITHUB_REPOSITORY"]])
        check("2 list does not hold the other job", status, {"other_listed": OTHER in ids}, OTHER not in ids)

for name in ["why", "logs"]:
    status, body = tool(token, name, {"job": OWN})
    check("1 own mcp " + name, status, body, status == 200 and isinstance(body, dict) and "result" in body and not body["result"].get("isError"), 700)

for method, tail in [("GET", "logs"), ("GET", "debug"), ("POST", "explain")]:
    status, body = request(method, API + "/v1/ci/jobs/" + OTHER + "/" + tail, token)
    check("2 other " + tail, status, body, status == 404 and code(body) == "not_found")
status, body = tool(token, "logs", {"job": OTHER})
check("2 other mcp logs", status, body, status in (200, 404) and ("error" in body or body.get("result", {}).get("isError") is True))

for name, arguments in [("storage_delete", {"ids": ["disk_bounds_check_none"]}), ("stop", {"job": "job_bounds_check_none"}), ("usage", {})]:
    status, body = tool(token, name, arguments)
    check("3 mcp " + name, status, body, status == 403 and code(body) == -32003)
for method, path in [("DELETE", "/v1/storage/disk_bounds_check_none"), ("DELETE", "/v1/ci/repos/xenobox-bot-test/bounds-check-none"), ("POST", "/v1/jobs/job_bounds_check_none/stop"), ("GET", "/v1/me")]:
    status, body = request(method, API + path, token, {} if method != "GET" else None)
    check("3 http " + method + " " + path, status, body, status == 403 and code(body) == "ci_read_only")
status, body = tool(token, "box_execute", {"code": "'storage_delete:' + box.call('storage_delete', {ids: ['disk_bounds_check_none']}).isError"})
check("3 box_execute storage_delete", status, body, status == 200 and "storage_delete:true" in json.dumps(body))

status, body = request("DELETE", API + "/v1/auth/token", token)
check("end token removed", status, body, status in (200, 204))
status, body = request("GET", API + "/v1/ci/jobs", token)
check("end removed token refused", status, body, status == 401)
print(json.dumps({"failed": failed}))
sys.exit(1 if failed else 0)
