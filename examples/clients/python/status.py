#!/usr/bin/env python3
"""Secure VPN Panel — Python 3 API client example.

Calls GET /api/health (public) and GET /api/status (Bearer token),
prints both JSON responses, exits 1 on any failure. Stdlib only
(urllib), nothing to pip install.

Usage:
    SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> python3 status.py
"""

import json
import os
import sys
import urllib.error
import urllib.request

BASE = (os.environ.get("SVP_AGENT_URL") or "http://127.0.0.1:8787").rstrip("/")
TOKEN = os.environ.get("SVP_AGENT_TOKEN", "")


def get(path, headers=None):
    """GET BASE+path, print status + body, return True on HTTP 200."""
    req = urllib.request.Request(
        BASE + path, headers={"Accept": "application/json", **(headers or {})}
    )
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            code, text = resp.status, resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:  # 401/404/... still have a JSON body
        code, text = exc.code, exc.read().decode("utf-8", "replace")
    print(f"GET {path} -> {code}")
    try:
        print(json.dumps(json.loads(text), indent=2))
    except ValueError:
        print(text)
    return code == 200


def main():
    if not TOKEN:
        print("warning: SVP_AGENT_TOKEN is not set; /api/status will fail", file=sys.stderr)
    try:
        health_ok = get("/api/health")
        status_ok = get("/api/status", {"Authorization": f"Bearer {TOKEN}"})
    except (urllib.error.URLError, OSError) as exc:
        print(f"error: cannot reach agent at {BASE}: {exc}", file=sys.stderr)
        return 1
    return 0 if (health_ok and status_ok) else 1


if __name__ == "__main__":
    sys.exit(main())
