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
  POST   /api/uuid              -> server-generated UUID {uuid}
  GET    /api/online-users      -> online users stored on this VPS
  POST   /api/online-users      -> create user; UUID generated on the VPS
  PUT/PATCH /api/online-users/<uuid> -> update (name/enabled/expiry/...)
  DELETE /api/online-users/<uuid>    -> delete online user
  GET    /api/online-users/<uuid>/config -> VLESS link + WG/Xray config text
  GET    /api/online            -> live online status per user
  POST   /api/heartbeat         -> {uuid} (+ admin token, or sub_token)

Online users persist in SVP_ONLINE_STORE (JSON, atomic writes; default
./svp-online-store.json — set it to e.g. /var/lib/secure-vpn-panel/store.json
on a real VPS and keep that file private). Config generation uses
SVP_PUBLIC_HOST, SVP_XRAY_PORT, SVP_XRAY_SNI, SVP_REALITY_PBK,
SVP_REALITY_SID, SVP_WG_PUBLIC_KEY, SVP_WG_PORT, SVP_DNS. The same
/sub/<token> endpoint also serves subscriptions from the online store.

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
import secrets
import shutil
import subprocess
import sys
import threading
import time
import urllib.request
import uuid as uuid_mod
from collections import defaultdict, deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, quote, unquote, urlparse

VERSION = "2.3.0"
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
ONLINE_STORE = os.environ.get("SVP_ONLINE_STORE", "svp-online-store.json")
PUBLIC_HOST = os.environ.get("SVP_PUBLIC_HOST", "vpn.example.com")
XRAY_PORT = os.environ.get("SVP_XRAY_PORT", "443")
XRAY_SNI = os.environ.get("SVP_XRAY_SNI", "www.speedtest.net")
REALITY_PBK = os.environ.get("SVP_REALITY_PBK", "")
REALITY_SID = os.environ.get("SVP_REALITY_SID", "")
WG_PUBLIC_KEY = os.environ.get("SVP_WG_PUBLIC_KEY", "")
WG_PORT = os.environ.get("SVP_WG_PORT", "51820")
ONLINE_DNS = os.environ.get("SVP_DNS", "1.1.1.1")
XRAY_STATS_URL = os.environ.get("SVP_XRAY_STATS_URL", "")  # optional JSON proxy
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
        "online": online_summary(),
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


# -- online users / UUID / config (v2.3.0) --------------------------------
# Users live ON the VPS in a JSON store, so the UUID and the config are
# generated and served online by the server itself, not by the browser.

_store_lock = threading.Lock()
UUID_RE = re.compile(r"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")


def _now_iso():
    return time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())


def load_store():
    try:
        with open(ONLINE_STORE, encoding="utf-8") as fh:
            data = json.load(fh)
        if isinstance(data, dict) and isinstance(data.get("users"), list):
            return data
    except (OSError, ValueError):
        pass
    return {"users": []}


def save_store(store):
    folder = os.path.dirname(os.path.abspath(ONLINE_STORE))
    os.makedirs(folder, exist_ok=True)
    tmp = ONLINE_STORE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(store, fh, ensure_ascii=False, indent=2)
        fh.write("\n")
    try:
        os.chmod(tmp, 0o600)
    except OSError:
        pass
    os.replace(tmp, ONLINE_STORE)  # atomic on POSIX


def user_expired(u):
    exp = str(u.get("expires_at") or "")
    return bool(exp) and exp[:10] < time.strftime("%Y-%m-%d", time.gmtime())


def public_user(u, include_secret=False):
    out = {k: u.get(k) for k in (
        "uuid", "name", "enabled", "created_at", "updated_at", "expires_at",
        "traffic_limit_gb", "note", "wg_address", "wg_public_key",
        "last_seen", "last_heartbeat")}
    out["expired"] = user_expired(u)
    out["subscription_path"] = "/sub/" + str(u.get("sub_token", ""))
    if include_secret:
        out["sub_token"] = u.get("sub_token", "")
    return out


def next_wg_address(users):
    used = {str(u.get("wg_address", "")).split("/")[0] for u in users}
    for i in range(2, 250):
        if f"10.8.0.{i}" not in used:
            return f"10.8.0.{i}/32"
    return "10.8.0.2/32"


def clean_user_fields(data, base=None):
    u = dict(base or {})
    if "name" in data or base is None:
        u["name"] = str(data.get("name", "user")).strip()[:80] or "user"
    if "enabled" in data:
        u["enabled"] = bool(data["enabled"])
    elif base is None:
        u["enabled"] = True
    for key, limit in (("expires_at", 32), ("note", 200), ("wg_public_key", 64)):
        if key in data:
            u[key] = str(data.get(key) or "").strip()[:limit]
        elif base is None:
            u[key] = ""
    if u.get("wg_public_key") and not KEY_RE.match(u["wg_public_key"]):
        raise ValueError("wg_public_key must be a 44-char base64 WireGuard key")
    if "traffic_limit_gb" in data or base is None:
        try:
            u["traffic_limit_gb"] = max(0, float(data.get("traffic_limit_gb") or 0))
        except (TypeError, ValueError):
            raise ValueError("traffic_limit_gb must be a number")
    return u


def vless_link(u):
    remark = quote(str(u.get("name") or "Secure-VPN"), safe="")
    pbk = REALITY_PBK or "REPLACE_WITH_REALITY_PUBLIC_KEY"
    sid = REALITY_SID or "0123456789abcdef"
    return (f"vless://{u['uuid']}@{PUBLIC_HOST}:{XRAY_PORT}"
            f"?encryption=none&security=reality&sni={XRAY_SNI}"
            f"&fp=chrome&pbk={pbk}&sid={sid}&type=tcp"
            f"&flow=xtls-rprx-vision#{remark}")


def config_for(u):
    link = vless_link(u)
    wg_conf = (
        "[Interface]\n"
        "# PrivateKey stays on the client device — generate it there and\n"
        "# send only the public key to the panel (wg_public_key).\n"
        "PrivateKey = REPLACE_WITH_CLIENT_PRIVATE_KEY\n"
        f"Address = {u.get('wg_address') or '10.8.0.2/32'}\n"
        f"DNS = {ONLINE_DNS}\n\n"
        "[Peer]\n"
        f"PublicKey = {WG_PUBLIC_KEY or 'REPLACE_WITH_SERVER_PUBLIC_KEY'}\n"
        "AllowedIPs = 0.0.0.0/0, ::/0\n"
        f"Endpoint = {PUBLIC_HOST}:{WG_PORT}\n"
        "PersistentKeepalive = 25\n")
    xray_client = {
        "log": {"loglevel": "warning"},
        "inbounds": [{"tag": "socks", "port": 10808, "protocol": "socks",
                      "settings": {"udp": True}}],
        "outbounds": [{"tag": "proxy", "protocol": "vless", "settings": {
            "vnext": [{"address": PUBLIC_HOST, "port": int(XRAY_PORT) if XRAY_PORT.isdigit() else 443,
                       "users": [{"id": u["uuid"], "encryption": "none",
                                  "flow": "xtls-rprx-vision"}]}]},
            "streamSettings": {"network": "tcp", "security": "reality",
                               "realitySettings": {"serverName": XRAY_SNI,
                                                   "fingerprint": "chrome",
                                                   "publicKey": REALITY_PBK or "REPLACE_WITH_REALITY_PUBLIC_KEY",
                                                   "shortId": REALITY_SID or "0123456789abcdef"}}}],
    }
    return {
        "ok": True,
        "user": public_user(u, include_secret=True),
        "uuid": u["uuid"],
        "vless_link": link,
        "wireguard_config": wg_conf,
        "xray_client_config": json.dumps(xray_client, indent=2),
        "xray_server_client_entry": {"id": u["uuid"], "email": str(u.get("name") or u["uuid"]),
                                     "flow": "xtls-rprx-vision"},
        "subscription_path": "/sub/" + str(u.get("sub_token", "")),
        "host_configured": PUBLIC_HOST != "vpn.example.com",
        "reality_configured": bool(REALITY_PBK),
        "note": ("Generated on the VPS. Set SVP_PUBLIC_HOST / SVP_REALITY_PBK / "
                 "SVP_WG_PUBLIC_KEY in the agent env for a ready-to-connect config; "
                 "add xray_server_client_entry to your Xray server inbound clients."),
    }


def online_sub_entry(given_token):
    """Subscription entry from the online store, or None (constant-time)."""
    given_hash = hashlib.sha256(str(given_token or "").encode("utf-8")).digest()
    found = None
    for u in load_store()["users"]:
        known_hash = hashlib.sha256(str(u.get("sub_token", "")).encode("utf-8")).digest()
        if hmac.compare_digest(given_hash, known_hash):
            found = u  # no early break
    if not found or not found.get("enabled", True) or user_expired(found):
        return None
    link = vless_link(found)
    clash = ("proxies:\n  - name: \"" + str(found.get("name") or "Secure-VPN").replace('"', "'") +
             "\"\n    type: vless\n    server: " + PUBLIC_HOST +
             "\n    port: " + str(XRAY_PORT) + "\n    uuid: " + found["uuid"] +
             "\n    network: tcp\n    tls: true\n    udp: true\n    flow: xtls-rprx-vision" +
             "\n    servername: " + XRAY_SNI + "\n    reality-opts:\n      public-key: " +
             (REALITY_PBK or "REPLACE_WITH_REALITY_PUBLIC_KEY") +
             "\n      short-id: " + (REALITY_SID or "0123456789abcdef") +
             "\n    client-fingerprint: chrome\n")
    singbox = json.dumps({"outbounds": [{"type": "vless", "tag": "proxy",
        "server": PUBLIC_HOST, "server_port": int(XRAY_PORT) if XRAY_PORT.isdigit() else 443,
        "uuid": found["uuid"], "flow": "xtls-rprx-vision",
        "tls": {"enabled": True, "server_name": XRAY_SNI,
                "reality": {"enabled": True, "public_key": REALITY_PBK or "REPLACE_WITH_REALITY_PUBLIC_KEY",
                            "short_id": REALITY_SID or "0123456789abcdef"}}}]}, indent=2)
    expire = 0
    if found.get("expires_at"):
        try:
            expire = int(time.mktime(time.strptime(str(found["expires_at"])[:10], "%Y-%m-%d")))
        except ValueError:
            expire = 0
    return {"body": base64.b64encode(link.encode()).decode(), "bodyClash": clash,
            "bodySingbox": singbox, "title": str(found.get("name") or "Secure VPN Panel"),
            "filename": "subscription.txt",
            "total": int(float(found.get("traffic_limit_gb") or 0) * 1024 ** 3),
            "expire": expire}


def xray_online_ids():
    """Optional: JSON stats proxy (SVP_XRAY_STATS_URL) -> set of uuid/email.

    Xray's native stats API is gRPC, so without a small JSON proxy the
    honest answer is 'unknown' and heartbeat/WireGuard decide instead.
    """
    if not XRAY_STATS_URL:
        return None
    try:
        with urllib.request.urlopen(XRAY_STATS_URL, timeout=3) as resp:
            data = json.loads(resp.read(65536).decode("utf-8", "replace"))
        ids = set()
        raw = data.get("online") or data.get("users") or data if isinstance(data, dict) else data
        for item in raw or []:
            if isinstance(item, str):
                ids.add(item)
            elif isinstance(item, dict):
                for k in ("uuid", "id", "email", "name"):
                    if item.get(k):
                        ids.add(str(item[k]))
        return ids
    except Exception:
        return None


def online_rows():
    users = load_store()["users"]
    _, peers = wg_peers()
    handshake = {p["public_key"]: p["latest_handshake"] for p in peers}
    xray_ids = xray_online_ids()
    now = time.time()
    rows = []
    for u in users:
        hb = u.get("last_heartbeat") or 0
        wg_hs = handshake.get(u.get("wg_public_key") or "", 0)
        last = max(hb or 0, wg_hs or 0)
        if not u.get("enabled", True) or user_expired(u):
            state, source = "disabled", "store"
        elif xray_ids is not None and (u["uuid"] in xray_ids or str(u.get("name")) in xray_ids):
            state, source = "online", "xray-stats"
        elif last and now - last <= 180:
            state = "online"
            source = "heartbeat" if (hb or 0) >= (wg_hs or 0) else "wireguard-handshake"
        elif last:
            state, source = "offline", "last-seen"
        else:
            state, source = "unknown", "no-signal-yet"
        rows.append({"uuid": u["uuid"], "name": u.get("name"), "enabled": bool(u.get("enabled", True)),
                     "expired": user_expired(u), "status": state, "source": source,
                     "last_seen": (time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(last)) if last else None),
                     "wg_address": u.get("wg_address")})
    return rows


def online_summary():
    try:
        rows = online_rows()
        return {"users": len(rows),
                "online": sum(1 for r in rows if r["status"] == "online"),
                "store": ONLINE_STORE}
    except Exception:
        return {"users": 0, "online": 0, "store": ONLINE_STORE}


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
            entry = online_sub_entry(given_token)  # v2.3.0: online store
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


    def read_json_body(self):
        length = max(0, min(int(self.headers.get("Content-Length", "0") or 0), 65536))
        data = json.loads(self.rfile.read(length) or b"{}")
        if not isinstance(data, dict):
            raise ValueError("JSON body must be an object")
        return data

    def online_user_or_404(self, uid):
        if not UUID_RE.match(uid or ""):
            self.send_json(400, {"ok": False, "error": "invalid uuid"})
            return None, None
        store = load_store()
        for u in store["users"]:
            if u.get("uuid") == uid:
                return store, u
        self.send_json(404, {"ok": False, "error": "online user not found"})
        return None, None

    def do_OPTIONS(self):
        origin = self.headers.get("Origin", "")
        self.send_response(204)
        if origin and origin in CORS_ORIGINS:
            self.send_header("Access-Control-Allow-Origin", origin)
            self.send_header("Access-Control-Allow-Methods", "GET, POST, PUT, PATCH, DELETE, OPTIONS")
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
        elif path == "/api/online-users":
            users = load_store()["users"]
            self.send_json(200, {"ok": True, "count": len(users),
                                 "users": [public_user(u) for u in users]})
        elif path == "/api/online":
            rows = online_rows()
            self.send_json(200, {"ok": True, "count": len(rows),
                                 "online": sum(1 for r in rows if r["status"] == "online"),
                                 "users": rows,
                                 "xray_stats": "configured" if XRAY_STATS_URL else "not-configured (heartbeat/WireGuard used)"})
        elif path.startswith("/api/online-users/") and path.endswith("/config"):
            uid = unquote(path[len("/api/online-users/"):-len("/config")]).strip("/")
            _, u = self.online_user_or_404(uid)
            if u:
                audit("online-config", uid)
                self.send_json(200, config_for(u))
        elif path.startswith("/api/online-users/"):
            uid = unquote(path[len("/api/online-users/"):]).strip("/")
            _, u = self.online_user_or_404(uid)
            if u:
                self.send_json(200, {"ok": True, "user": public_user(u)})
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
        if path == "/api/heartbeat":
            self.handle_heartbeat()
            return
        if not self.guard():
            return
        if path == "/api/uuid":
            uid = str(uuid_mod.uuid4())
            audit("uuid-generated", uid)
            self.send_json(200, {"ok": True, "uuid": uid, "generated_on": "vps"})
            return
        try:
            data = self.read_json_body()
        except (ValueError, json.JSONDecodeError):
            self.send_json(400, {"ok": False, "error": "invalid JSON body"})
            return
        if path == "/api/online-users":
            try:
                fields = clean_user_fields(data)
            except ValueError as exc:
                self.send_json(400, {"ok": False, "error": str(exc)})
                return
            with _store_lock:
                store = load_store()
                u = dict(fields)
                u.update({"uuid": str(uuid_mod.uuid4()),
                          "sub_token": secrets.token_urlsafe(24),
                          "wg_address": next_wg_address(store["users"]),
                          "created_at": _now_iso(), "updated_at": _now_iso(),
                          "last_seen": None, "last_heartbeat": None})
                store["users"].append(u)
                save_store(store)
            audit("online-user-create", u["uuid"])
            self.send_json(201, {"ok": True, "user": public_user(u, include_secret=True),
                                 "config": config_for(u)})
            return
        if path != "/api/peers":
            self.send_json(404, {"ok": False, "error": "not found"})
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


    def handle_heartbeat(self):
        # Admin token, or the user's own subscription token as credential.
        if self.rate_limited():
            self.send_json(429, {"ok": False, "error": "rate limited"})
            return
        try:
            data = self.read_json_body()
        except (ValueError, json.JSONDecodeError):
            self.send_json(400, {"ok": False, "error": "invalid JSON body"})
            return
        uid = str(data.get("uuid", "")).strip()
        if not UUID_RE.match(uid):
            self.send_json(400, {"ok": False, "error": "invalid uuid"})
            return
        with _store_lock:
            store = load_store()
            u = next((x for x in store["users"] if x.get("uuid") == uid), None)
            if u is None:
                self.send_json(404, {"ok": False, "error": "online user not found"})
                return
            sub_ok = hmac.compare_digest(
                hashlib.sha256(str(data.get("sub_token", "")).encode()).digest(),
                hashlib.sha256(str(u.get("sub_token", "")).encode()).digest())
            if not (self.authorized() or (data.get("sub_token") and sub_ok)):
                audit("auth-failed", self.client_address[0])
                self.send_json(401, {"ok": False, "error": "unauthorized: bad or missing token"})
                return
            u["last_heartbeat"] = int(time.time())
            u["last_seen"] = _now_iso()
            save_store(store)
        audit("heartbeat", uid)
        self.send_json(200, {"ok": True, "uuid": uid, "status": "online", "last_seen": u["last_seen"]})

    def do_PUT(self):
        self._safe(lambda: self._do_update())

    def do_PATCH(self):
        self._safe(lambda: self._do_update())

    def _do_update(self):
        path = urlparse(self.path).path.rstrip("/")
        if not self.guard():
            return
        prefix = "/api/online-users/"
        if not path.startswith(prefix):
            self.send_json(404, {"ok": False, "error": "not found"})
            return
        uid = unquote(path[len(prefix):]).strip("/")
        try:
            data = self.read_json_body()
        except (ValueError, json.JSONDecodeError):
            self.send_json(400, {"ok": False, "error": "invalid JSON body"})
            return
        with _store_lock:
            store, u = self.online_user_or_404(uid)
            if not u:
                return
            try:
                updated = clean_user_fields(data, base=u)
            except ValueError as exc:
                self.send_json(400, {"ok": False, "error": str(exc)})
                return
            if data.get("regenerate_sub_token"):
                updated["sub_token"] = secrets.token_urlsafe(24)
            updated["updated_at"] = _now_iso()
            store["users"] = [updated if x.get("uuid") == uid else x for x in store["users"]]
            save_store(store)
        audit("online-user-update", uid)
        self.send_json(200, {"ok": True, "user": public_user(updated, include_secret=True)})

    def do_DELETE(self):
        self._safe(self._do_DELETE)

    def _do_DELETE(self):
        path = urlparse(self.path).path
        if not self.guard():
            return
        if path.startswith("/api/online-users/"):
            uid = unquote(path[len("/api/online-users/"):]).strip("/")
            if not UUID_RE.match(uid):
                self.send_json(400, {"ok": False, "error": "invalid uuid"})
                return
            with _store_lock:
                store = load_store()
                before = len(store["users"])
                store["users"] = [x for x in store["users"] if x.get("uuid") != uid]
                if len(store["users"]) == before:
                    self.send_json(404, {"ok": False, "error": "online user not found"})
                    return
                save_store(store)
            audit("online-user-delete", uid)
            self.send_json(200, {"ok": True, "deleted": uid})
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
