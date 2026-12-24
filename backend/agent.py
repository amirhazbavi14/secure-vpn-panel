#!/usr/bin/env python3
"""Secure VPN Panel — VPS backend agent (Python 3 standard library only).

Runs on YOUR VPS next to WireGuard and lets the panel talk to the server
over a token-authenticated HTTP JSON API.

Security model (read docs/vps-connection.md):
- The API token comes from the SVP_AGENT_TOKEN environment variable.
  It is never hard-coded and never committed to git.
- Binds to 127.0.0.1 by default. Put it behind an HTTPS reverse proxy
  (Caddy/Nginx) before exposing it; never expose it plain to the internet.
- Every API request needs `Authorization: Bearer <token>` (constant-time
  compare). The only public routes are `/api/health` and `/sub/<token>`,
  where the unguessable subscription token in the path is itself the
  secret (also constant-time compared).
- Basic per-IP rate limiting and an append-only audit log.
- CORS is restricted to SVP_CORS_ORIGINS (comma-separated); default: none.

Endpoints:
  GET    /api/health            -> {"ok": true, "version": ...}
  GET    /api/status            -> uptime, load, WireGuard peers, xray {installed, running}
  GET    /api/peers             -> list WireGuard peers + traffic counters
  POST   /api/peers             -> add peer {public_key, allowed_ips, name?}
  DELETE /api/peers/<pubkey>    -> remove peer (URL-encode the key)
  GET    /api/logs              -> recent audit-log entries (token required)
  GET    /sub/<token>           -> subscription body (public; token = secret)
                                   ?format=plain|clash|singbox (default plain)

Subscriptions come from SVP_SUB_TOKENS_JSON (inline JSON) and/or the
SVP_SUB_FILE JSON file: an object mapping token -> {body, bodyClash?,
bodySingbox?, upload, download, total, expire, filename, title?}.
The map is re-read on every /sub fetch, so edits apply without a
restart. Never commit real subscription tokens; serve over HTTPS.

WireGuard is driven through the `wg` CLI when available; when it is not
(e.g. local testing), status/peers degrade gracefully with
"wireguard": {"available": false, ...} instead of crashing.
Adding/removing peers applies to the running interface (`wg set`) and,
when SVP_WG_CONF points at a writable wg0.conf, persists there too.
"""
import base64
import hashlib
import hmac
import json
import os
import re
import shutil
import subprocess
import sys
import time
from collections import defaultdict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, unquote, urlparse

VERSION = "2.2.0"
TOKEN = os.environ.get("SVP_AGENT_TOKEN", "")
HOST = os.environ.get("SVP_AGENT_HOST", "127.0.0.1")
PORT = int(os.environ.get("SVP_AGENT_PORT", "8787"))
WG_IFACE = os.environ.get("SVP_WG_IFACE", "wg0")
WG_CONF = os.environ.get("SVP_WG_CONF", "")  # e.g. /etc/wireguard/wg0.conf
AUDIT_LOG = os.environ.get("SVP_AUDIT_LOG", "")  # e.g. /var/log/svp-agent.log
CORS_ORIGINS = [o.strip() for o in os.environ.get("SVP_CORS_ORIGINS", "").split(",") if o.strip()]
RATE_LIMIT = int(os.environ.get("SVP_RATE_LIMIT", "60"))  # requests / minute / IP
SUB_TOKENS_JSON = os.environ.get("SVP_SUB_TOKENS_JSON", "")  # inline token map JSON
SUB_FILE = os.environ.get("SVP_SUB_FILE", "")  # path to token map JSON file
STARTED = time.time()

_hits = defaultdict(deque)
_recent_audit = deque(maxlen=200)  # in-memory ring for /api/logs
KEY_RE = re.compile(r"^[A-Za-z0-9+/]{43}=$")
CIDR_RE = re.compile(r"^[0-9a-fA-F:./, ]+$")


def audit(action, detail=""):
    line = f"{time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())} {action} {detail}".strip()
    _recent_audit.append(line)
    print(line, flush=True)
    if AUDIT_LOG:
        try:
            with open(AUDIT_LOG, "a", encoding="utf-8") as fh:
                fh.write(line + "\n")
        except OSError:
            pass


def run(cmd, timeout=10):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout.strip(), p.stderr.strip()
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, "", str(exc)


def wg_available():
    return shutil.which("wg") is not None


def wg_peers():
    """Return (available, peers list). Parses `wg show <iface> dump`."""
    if not wg_available():
        return False, []
    rc, out, _ = run(["wg", "show", WG_IFACE, "dump"])
    if rc != 0 or not out:
        return False, []
    peers = []
    for line in out.splitlines()[1:]:  # first line is the interface itself
        f = line.split("\t")
        if len(f) < 8:
            continue
        peers.append({
            "public_key": f[0],
            "endpoint": None if f[2] == "(none)" else f[2],
            "allowed_ips": f[3],
            "latest_handshake": int(f[4]) if f[4].isdigit() else 0,
            "transfer_rx_bytes": int(f[5]) if f[5].isdigit() else 0,
            "transfer_tx_bytes": int(f[6]) if f[6].isdigit() else 0,
            "persistent_keepalive": f[7],
        })
    return True, peers


def xray_status():
    """{"installed", "running"} for Xray-core; graceful when absent.

    Running is `systemctl is-active xray` (short timeout); installed is
    the binary on PATH / in the usual install locations, or implied by
    a running service. No systemd / no xray -> both False, never raises.
    """
    running = False
    if shutil.which("systemctl"):
        rc, out, _ = run(["systemctl", "is-active", "xray"], timeout=3)
        running = rc == 0 and out == "active"
    installed = running or shutil.which("xray") is not None or any(
        os.access(p, os.X_OK) for p in ("/usr/local/bin/xray", "/usr/bin/xray")
    )
    return {"installed": bool(installed), "running": bool(running)}


def status():
    avail, peers = wg_peers()
    load = None
    try:
        load = list(os.getloadavg())
    except OSError:
        pass
    return {
        "ok": True,
        "version": VERSION,
        "uptime_seconds": int(time.time() - STARTED),
        "load_average": load,
        "wireguard": {
            "available": avail,
            "interface": WG_IFACE,
            "peer_count": len(peers),
            "peers": peers,
        },
        "xray": xray_status(),
    }


def persist_peer(public_key, allowed_ips, name, remove=False):
    """Best-effort persistence into wg0.conf when SVP_WG_CONF is set."""
    if not WG_CONF:
        return "not-configured"
    try:
        text = ""
        if os.path.exists(WG_CONF):
            with open(WG_CONF, encoding="utf-8") as fh:
                text = fh.read()
        blocks = re.split(r"\n(?=\[Peer\])", text)
        kept = [b for b in blocks if f"PublicKey = {public_key}" not in b]
        text = "\n".join(kept).rstrip() + "\n"
        if not remove:
            label = f"# {name}\n" if name else ""
            text += f"\n[Peer]\n{label}PublicKey = {public_key}\nAllowedIPs = {allowed_ips}\n"
        tmp = WG_CONF + ".tmp"
        with open(tmp, "w", encoding="utf-8") as fh:
            fh.write(text)
        os.replace(tmp, WG_CONF)
        return "saved"
    except OSError as exc:
        return f"error: {exc}"


# -- subscription endpoint (/sub/<token>) --------------------------------

SUB_FORMATS = ("plain", "clash", "singbox")


def load_sub_tokens():
    """Token map from SVP_SUB_FILE, overridden/extended by SVP_SUB_TOKENS_JSON.

    Re-read per fetch so rotation needs no restart. A broken source is
    audit-logged by source name only (never its contents) and treated as
    empty, so a config typo yields 404s instead of a crash or a leak.
    """
    token_map = {}

    def merge(raw, source):
        if not raw:
            return
        try:
            parsed = json.loads(raw)
            if not isinstance(parsed, dict):
                raise ValueError("not an object")
            token_map.update(parsed)
        except (ValueError, TypeError):
            audit("sub-config-error", f"source={source}")

    if SUB_FILE:
        try:
            with open(SUB_FILE, encoding="utf-8") as fh:
                merge(fh.read(), "file")
        except OSError:
            audit("sub-config-error", "source=file")
    merge(SUB_TOKENS_JSON, "env")
    return token_map


def sub_int(value):
    try:
        if isinstance(value, bool):
            return 0
        if isinstance(value, int):
            return value if value > 0 else 0
        number = float(str(value).strip())
    except (TypeError, ValueError):
        return 0
    return int(number) if number > 0 else 0


def sub_pick(entry, keys):
    for key in keys:
        if isinstance(entry.get(key), str) and entry[key] != "":
            return entry[key]
    return ""


def safe_sub_filename(name, fmt):
    cleaned = re.sub(r"[^A-Za-z0-9._-]+", "-", str(name or "").replace("\\", "/").split("/")[-1])
    cleaned = cleaned.strip(".-")[:100].strip(".-")
    if cleaned:
        return cleaned
    return {"clash": "clash.yaml", "singbox": "singbox.json"}.get(fmt, "subscription.txt")


def safe_sub_title(entry, filename):
    title = sub_pick(entry, ("title", "profileTitle", "name")).strip()[:100]
    if not title:
        title = re.sub(r"\.[^.]*$", "", filename) or "Secure VPN Panel"
    # Header values must be ASCII; non-ASCII titles use the base64: form
    # subscription clients understand.
    if all(0x20 <= ord(ch) <= 0x7E for ch in title):
        return title
    return "base64:" + base64.b64encode(title.encode("utf-8")).decode("ascii")


class Handler(BaseHTTPRequestHandler):
    server_version = "SVPAgent/" + VERSION

    def log_message(self, fmt, *args):  # quiet default logging; audit() covers it
        pass

    # -- helpers ---------------------------------------------------------
    def send_json(self, code, obj):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        origin = self.headers.get("Origin", "")
        if origin and origin in CORS_ORIGINS:
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Vary", "Origin")
        self.end_headers()
        self.wfile.write(body)

    def rate_limited(self):
        now = time.time()
        q = _hits[self.client_address[0]]
        while q and q[0] < now - 60:
            q.popleft()
        q.append(now)
        return len(q) > RATE_LIMIT

    def authorized(self):
        if not TOKEN:
            return False
        given = self.headers.get("Authorization", "")
        if given.startswith("Bearer "):
            given = given[7:]
        else:
            given = self.headers.get("X-SVP-Token", "")
        return hmac.compare_digest(given.strip(), TOKEN)

    def guard(self):
        if self.rate_limited():
            self.send_json(429, {"ok": False, "error": "rate limited"})
            return False
        if not self.authorized():
            audit("auth-failed", self.client_address[0])
            self.send_json(401, {"ok": False, "error": "unauthorized: bad or missing token"})
            return False
        return True

    def send_sub_text(self, code, text, extra_headers=None):
        body = text.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        for name, value in (extra_headers or {}).items():
            self.send_header(name, value)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def handle_sub(self, given_token, format_raw):
        # Public route: the token in the path is the secret, so there is
        # no Bearer check — but rate limiting still applies, the compare
        # is constant-time over every known token, and the audit log
        # records only ok/fail + format, never the token (or client IP).
        fmt = str(format_raw or "plain").lower()
        log_format = fmt if fmt in SUB_FORMATS else "invalid"
        if self.rate_limited():
            audit("sub-fetch", f"fail format={log_format}")
            self.send_sub_text(429, "rate limited\n")
            return
        given_hash = hashlib.sha256(str(given_token or "").encode("utf-8")).digest()
        entry = None
        for known, value in load_sub_tokens().items():
            known_hash = hashlib.sha256(str(known).encode("utf-8")).digest()
            if hmac.compare_digest(given_hash, known_hash):
                entry = value  # no early break
        if entry is None:
            audit("sub-fetch", f"fail format={log_format}")
            self.send_sub_text(404, "not found\n")
            return
        if fmt not in SUB_FORMATS:
            audit("sub-fetch", "fail format=invalid")
            self.send_sub_text(400, "format must be plain, clash or singbox\n")
            return
        if isinstance(entry, str):
            entry = {"body": entry}  # shorthand
        if not isinstance(entry, dict):
            entry = {}
        if fmt == "clash":
            body = sub_pick(entry, ("bodyClash", "body_clash", "body"))
        elif fmt == "singbox":
            body = sub_pick(entry, ("bodySingbox", "body_singbox", "body"))
        else:
            body = sub_pick(entry, ("body",))
        if not body:
            audit("sub-fetch", f"fail format={fmt}")
            self.send_sub_text(404, "not found\n")
            return
        filename = safe_sub_filename(sub_pick(entry, ("filename",)), fmt)
        userinfo = (
            f"upload={sub_int(entry.get('upload'))}; download={sub_int(entry.get('download'))}; "
            f"total={sub_int(entry.get('total'))}; expire={sub_int(entry.get('expire'))}"
        )
        audit("sub-fetch", f"ok format={fmt}")
        self.send_sub_text(200, body, {
            "subscription-userinfo": userinfo,
            "profile-title": safe_sub_title(entry, filename),
            "Content-Disposition": f'attachment; filename="{filename}"',
        })

    # -- routes ----------------------------------------------------------
    def _safe(self, fn):
        try:
            fn()
        except (BrokenPipeError, ConnectionResetError):
            pass
        except Exception as exc:  # never crash the agent on one bad request
            # Redact subscription tokens: /sub/<token> must never reach the log.
            safe_path = re.sub(r"/sub/[^/?\s]*", "/sub/[redacted]", str(self.path))
            safe_path = re.sub(r"([?&]sub=)[^&\s]*", r"\1[redacted]", safe_path)
            audit("error", f"{self.command} {safe_path}: {type(exc).__name__}: {exc}")
            try:
                self.send_json(500, {"ok": False, "error": "internal agent error (see /api/logs)"})
            except Exception:
                pass

    def do_OPTIONS(self):
        origin = self.headers.get("Origin", "")
        self.send_response(204)
        if origin and origin in CORS_ORIGINS:
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Access-Control-Allow-Methods", "GET, POST, DELETE, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type, X-SVP-Token")
            self.send_header("Vary", "Origin")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        self._safe(self._do_GET)

    def _do_GET(self):
        parsed = urlparse(self.path)
        path = parsed.path.rstrip("/") or "/"
        if path == "/sub" or path.startswith("/sub/"):
            # Subscription fetch: public, token in path (see handle_sub).
            raw_token = "" if path == "/sub" else path[len("/sub/"):]
            token = unquote(raw_token) if raw_token and "/" not in raw_token else ""
            fmt = parse_qs(parsed.query).get("format", ["plain"])[0]
            self.handle_sub(token, fmt)
            return
        if path in ("/", "/api/health"):
            # Health is intentionally public and reveals nothing sensitive.
            self.send_json(200, {"ok": True, "service": "secure-vpn-panel-agent", "version": VERSION})
            return
        if not self.guard():
            return
        if path == "/api/status":
            self.send_json(200, status())
        elif path == "/api/peers":
            avail, peers = wg_peers()
            self.send_json(200, {"ok": True, "wireguard_available": avail, "peers": peers})
        elif path == "/api/logs":
            entries = list(_recent_audit)
            if AUDIT_LOG and os.path.exists(AUDIT_LOG):
                try:
                    with open(AUDIT_LOG, encoding="utf-8", errors="replace") as fh:
                        entries = fh.read().splitlines()[-200:]
                except OSError:
                    pass
            self.send_json(200, {"ok": True, "count": len(entries), "logs": entries})
        else:
            self.send_json(404, {"ok": False, "error": "not found"})

    def do_POST(self):
        self._safe(self._do_POST)

    def _do_POST(self):
        path = urlparse(self.path).path.rstrip("/")
        if not self.guard():
            return
        if path != "/api/peers":
            self.send_json(404, {"ok": False, "error": "not found"})
            return
        try:
            length = max(0, min(int(self.headers.get("Content-Length", "0")), 65536))
            data = json.loads(self.rfile.read(length) or b"{}")
            if not isinstance(data, dict):
                raise ValueError("JSON body must be an object")
        except (ValueError, json.JSONDecodeError):
            self.send_json(400, {"ok": False, "error": "invalid JSON body"})
            return
        pub = str(data.get("public_key", "")).strip()
        allowed = str(data.get("allowed_ips", "")).strip()
        name = str(data.get("name", "")).strip()[:80]
        if not KEY_RE.match(pub):
            self.send_json(400, {"ok": False, "error": "public_key must be a 44-char base64 WireGuard key"})
            return
        if not allowed or not CIDR_RE.match(allowed):
            self.send_json(400, {"ok": False, "error": "allowed_ips must look like 10.8.0.2/32"})
            return
        applied = "wireguard-unavailable"
        if wg_available():
            rc, _, err = run(["wg", "set", WG_IFACE, "peer", pub, "allowed-ips", allowed])
            applied = "live" if rc == 0 else f"error: {err}"
        persisted = persist_peer(pub, allowed, name)
        if applied.startswith("error") or str(persisted).startswith("error"):
            audit("peer-add-error", f"{name or '-'} applied={applied} persisted={persisted}")
        audit("peer-add", f"{name or '-'} {allowed} applied={applied} persisted={persisted}")
        self.send_json(200, {"ok": True, "applied": applied, "persisted": persisted,
                             "public_key": pub, "allowed_ips": allowed})

    def do_DELETE(self):
        self._safe(self._do_DELETE)

    def _do_DELETE(self):
        path = urlparse(self.path).path
        if not self.guard():
            return
        prefix = "/api/peers/"
        if not path.startswith(prefix):
            self.send_json(404, {"ok": False, "error": "not found"})
            return
        pub = unquote(path[len(prefix):]).strip()
        if not KEY_RE.match(pub):
            self.send_json(400, {"ok": False, "error": "invalid public key"})
            return
        applied = "wireguard-unavailable"
        if wg_available():
            rc, _, err = run(["wg", "set", WG_IFACE, "peer", pub, "remove"])
            applied = "live" if rc == 0 else f"error: {err}"
        persisted = persist_peer(pub, "", "", remove=True)
        audit("peer-remove", f"applied={applied} persisted={persisted}")
        self.send_json(200, {"ok": True, "applied": applied, "persisted": persisted, "public_key": pub})


def main():
    if not TOKEN:
        sys.exit("SVP_AGENT_TOKEN is not set. Generate one (e.g. `openssl rand -hex 32`) "
                 "and export it before starting the agent. Refusing to run without a token.")
    if len(TOKEN) < 24:
        sys.exit("SVP_AGENT_TOKEN is too short (<24 chars). Use a long random token.")
    server = ThreadingHTTPServer((HOST, PORT), Handler)
    audit("start", f"listening on {HOST}:{PORT} iface={WG_IFACE} cors={CORS_ORIGINS or 'none'}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
