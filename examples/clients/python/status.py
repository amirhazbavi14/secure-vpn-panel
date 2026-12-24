#!/usr/bin/env python3
"""Secure VPN Panel - complete Python 3 client for the agent API.

Stdlib only (urllib). Subcommands: health, status, peers, logs,
add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
sub <token> [plain|clash|singbox], --help.
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
(Bearer token for /api/* except public health; never printed).
Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
"""
import json, os, sys
import urllib.error, urllib.parse, urllib.request

BASE = (os.environ.get("SVP_AGENT_URL") or "http://127.0.0.1:8787").rstrip("/")
TOKEN = os.environ.get("SVP_AGENT_TOKEN", "")
USAGE = """Usage: status.py <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"""

def request(method, path, auth=True, payload=None):
    if auth and not TOKEN:
        print("error: SVP_AGENT_TOKEN is not set (required for this command)", file=sys.stderr)
        return 2
    headers = {"Accept": "application/json"}
    if auth:
        headers["Authorization"] = "Bearer " + TOKEN
    data = None
    if payload is not None:
        data = json.dumps(payload).encode()
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            code, text = resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        code, text = exc.code, exc.read().decode("utf-8", "replace")
    except (urllib.error.URLError, OSError) as exc:
        print(f"error: cannot reach agent at {BASE}: {exc}", file=sys.stderr)
        return 1
    try:
        shown = json.dumps(json.loads(text), indent=2, ensure_ascii=False)
    except ValueError:
        shown = text.rstrip("\n")
    if 200 <= code < 300:
        print(shown)
        return 0
    print(f"error: {method} {path.split('?')[0]} -> HTTP {code}", file=sys.stderr)
    if shown:
        print(shown, file=sys.stderr)
    return 1

def main(argv):
    if not argv or argv[0] in ("-h", "--help", "help"):
        print(USAGE)
        return 0 if argv else 2
    cmd, args = argv[0], argv[1:]
    if cmd == "health" and not args:
        return request("GET", "/api/health", auth=False)
    if cmd in ("status", "peers", "logs") and not args:
        return request("GET", "/api/" + cmd)
    if cmd == "add-peer" and 2 <= len(args) <= 3:
        payload = {"public_key": args[0], "allowed_ips": args[1]}
        if len(args) == 3:
            payload["name"] = args[2]
        return request("POST", "/api/peers", payload=payload)
    if cmd == "remove-peer" and len(args) == 1:
        return request("DELETE", "/api/peers/" + urllib.parse.quote(args[0], safe=""))
    if cmd == "sub" and 1 <= len(args) <= 2:
        fmt = args[1] if len(args) == 2 else "plain"
        if fmt not in ("plain", "clash", "singbox"):
            print("error: format must be plain, clash or singbox", file=sys.stderr)
            return 2
        path = "/sub/" + urllib.parse.quote(args[0], safe="") + "?format=" + fmt
        return request("GET", path, auth=False)
    print(USAGE, file=sys.stderr)
    return 2

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
