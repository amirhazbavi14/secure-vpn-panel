#!/usr/bin/env python3
# Secure VPN Panel v2.5.1 - Python-first graphical desktop app + CLI.
# Stdlib only (Tkinter GUI, no pip installs). Default protocol: VLESS.
# GUI:  python panel.py            CLI:  python panel.py help
# Data: ~/secure-vpn-panel-data/panel-data.json (shared with panel.ps1/panel-cli.js)
import base64, json, os, secrets, subprocess, sys, threading, urllib.request, urllib.error
import uuid as uuidlib
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import quote, urlencode

VERSION = "2.5.1"
DEFAULT_SNI = "www.speedtest.net"
DATA_DIR = Path(os.environ.get("SVP_DATA_DIR", Path.home() / "secure-vpn-panel-data"))
DATA_FILE = DATA_DIR / "panel-data.json"
LOG_FILE = DATA_DIR / "panel.log"
REPO_DIR = Path(__file__).resolve().parent

LOCATIONS = [
    "Germany - Frankfurt", "Germany - Berlin", "Netherlands - Amsterdam",
    "France - Paris", "UK - London", "Finland - Helsinki", "Sweden - Stockholm",
    "Poland - Warsaw", "Austria - Vienna", "Switzerland - Zurich",
    "Spain - Madrid", "Italy - Milan", "Norway - Oslo", "Denmark - Copenhagen",
    "Ireland - Dublin", "Belgium - Brussels", "Czechia - Prague",
    "Turkey - Istanbul", "UAE - Dubai", "Qatar - Doha", "Saudi Arabia - Riyadh",
    "Israel - Tel Aviv", "Singapore - Singapore", "Japan - Tokyo",
    "South Korea - Seoul", "Hong Kong - Hong Kong", "Taiwan - Taipei",
    "India - Mumbai", "Indonesia - Jakarta", "Malaysia - Kuala Lumpur",
    "Thailand - Bangkok", "Vietnam - Ho Chi Minh", "Philippines - Manila",
    "Australia - Sydney", "New Zealand - Auckland", "USA - New York",
    "USA - Los Angeles", "USA - Chicago", "USA - Dallas", "USA - Seattle",
    "USA - Miami", "Canada - Toronto", "Canada - Vancouver", "Brazil - Sao Paulo",
    "Mexico - Mexico City", "Chile - Santiago", "South Africa - Johannesburg",
    "Egypt - Cairo", "Nigeria - Lagos", "Kenya - Nairobi",
    "Iran - Tehran (domestic)",
]
TUNNELS35 = [
    "VLESS+REALITY (default)", "VLESS+WS+TLS", "VLESS+gRPC", "VLESS+XHTTP",
    "VLESS+HTTPUpgrade", "VLESS+QUIC", "VMess+WS+TLS", "VMess+gRPC",
    "Trojan+TLS", "Trojan+WS", "Shadowsocks 2022", "Shadowsocks+plugin",
    "Hysteria2", "TUIC v5", "WireGuard", "AmneziaWG", "OpenVPN UDP",
    "OpenVPN TCP 443", "IKEv2/IPsec", "L2TP/IPsec", "SSTP", "SSH SOCKS5",
    "SSH local forward", "SSH remote forward", "wstunnel WS", "FRP reverse",
    "Cloudflare Tunnel", "Cloudflare Worker VLESS-WS", "Xray KCP",
    "Xray mKCP+seed", "DNS tunnel (iodine)", "ICMP tunnel", "NaiveProxy",
    "Juicity", "ShadowTLS",
]
assert len(LOCATIONS) == 51 and len(TUNNELS35) == 35

# ---------------- storage ----------------
def empty_data():
    return {"servers": [], "users": [], "plans": [], "orders": [], "settings": {}}

def load_data():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    if not DATA_FILE.exists():
        return empty_data()
    try:
        data = json.loads(DATA_FILE.read_text(encoding="utf-8-sig"))
        base = empty_data()
        for k in base:
            if isinstance(data.get(k), type(base[k])):
                base[k] = data[k]
        return base
    except Exception:
        backup = DATA_FILE.with_suffix(".corrupt-%s.json" % datetime.now().strftime("%Y%m%d%H%M%S"))
        try:
            backup.write_bytes(DATA_FILE.read_bytes())
        except Exception:
            pass
        return empty_data()

def save_data(data):
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    tmp = DATA_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(DATA_FILE)

def log(msg):
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    line = "%s %s\n" % (datetime.now().isoformat(timespec="seconds"), msg)
    with open(LOG_FILE, "a", encoding="utf-8") as f:
        f.write(line)
    return line.strip()

# ---------------- generators ----------------
def gen_uuid():
    return str(uuidlib.uuid4())

def vless_link(host, uid=None, port=443, sni=DEFAULT_SNI, name="SecureVPN",
               transport="tcp", security="reality", pbk="", sid="", path="/vless"):
    uid = uid or gen_uuid()
    q = {"encryption": "none", "security": security, "sni": sni,
         "fp": "chrome", "type": transport}
    if security == "reality":
        q.update({"flow": "xtls-rprx-vision", "pbk": pbk or "REPLACE_WITH_REALITY_PUBLIC_KEY",
                  "sid": sid or "0123abcd"})
    if transport in ("ws", "xhttp", "httpupgrade"):
        q.update({"host": host, "path": path})
    return "vless://%s@%s:%s?%s#%s" % (uid, host, port, urlencode(q), quote(name))

def wireguard_config(name="user", address="10.8.0.2/32", dns="1.1.1.1",
                     endpoint="vpn.example.com:51820", server_pub="REPLACE_WITH_SERVER_PUBLIC_KEY"):
    return ("[Interface]\n# %s - generate real keys with: wg genkey | tee private.key | wg pubkey > public.key\n"
            "PrivateKey = REPLACE_WITH_CLIENT_PRIVATE_KEY\nAddress = %s\nDNS = %s\nMTU = 1420\n\n"
            "[Peer]\nPublicKey = %s\nEndpoint = %s\nAllowedIPs = 0.0.0.0/0, ::/0\n"
            "PersistentKeepalive = 25\n") % (name, address, dns, server_pub, endpoint)

def national_rules():
    return {
        "direct_domains": ["domain:.ir", "domain:gov.ir", "domain:ac.ir",
                           "geosite:category-ir", "geosite:private"],
        "direct_ips": ["geoip:ir", "geoip:private"],
        "note": "Iran domestic (.ir, banking, gov) goes DIRECT (national network); "
                "everything else goes through the VLESS proxy. Needs geoip/geosite "
                "data files in the client (v2rayNG/Hiddify include them).",
    }

def xray_client_config(host, uid=None, sni=DEFAULT_SNI, pbk="", sid=""):
    uid = uid or gen_uuid()
    return {
        "log": {"loglevel": "warning"},
        "inbounds": [{"port": 10808, "protocol": "socks",
                      "settings": {"udp": True}, "sniffing": {"enabled": True,
                      "destOverride": ["http", "tls", "quic"]}}],
        "outbounds": [
            {"tag": "proxy", "protocol": "vless", "settings": {"vnext": [
                {"address": host, "port": 443, "users": [
                    {"id": uid, "encryption": "none", "flow": "xtls-rprx-vision"}]}]},
             "streamSettings": {"network": "tcp", "security": "reality",
                "realitySettings": {"serverName": sni, "fingerprint": "chrome",
                    "publicKey": pbk or "REPLACE_WITH_REALITY_PUBLIC_KEY",
                    "shortId": sid or "0123abcd", "spiderX": "/"}}},
            {"tag": "direct", "protocol": "freedom"},
            {"tag": "block", "protocol": "blackhole"}],
        "routing": {"domainStrategy": "IPIfNonMatch", "rules": [
            {"type": "field", "domain": national_rules()["direct_domains"], "outboundTag": "direct"},
            {"type": "field", "ip": national_rules()["direct_ips"], "outboundTag": "direct"},
            {"type": "field", "network": "tcp,udp", "outboundTag": "proxy"}]},
    }

def networkhome(host="vpn.example.com", uid=None, location=LOCATIONS[0]):
    uid = uid or gen_uuid()
    return {"feature": "NetworkHome", "mode": "instant-tunnel", "protocol": "vless",
            "model": TUNNELS35[0], "location": location, "uuid": uid,
            "link": vless_link(host, uid, name="NetworkHome " + location),
            "lan": {"socks_port": 10808, "share_on_lan": True,
                    "hint": "Point home devices to this PC IP:10808 (SOCKS5)"},
            "national_net": national_rules(),
            "xray_config": xray_client_config(host, uid)}

def cf50_users(host, location=LOCATIONS[0], days=90, count=50):
    expires = (datetime.now(timezone.utc) + timedelta(days=days)).date().isoformat()
    users = []
    for i in range(1, count + 1):
        uid, token = gen_uuid(), secrets.token_urlsafe(18)
        users.append({"name": "user%02d" % i, "uuid": uid, "token": token,
                      "expires": expires, "location": location, "traffic": "unlimited",
                      "link": vless_link(host, uid, transport="ws", security="tls",
                                         sni=host, path="/vless/" + uid,
                                         name="%s user%02d 90d" % (location, i)),
                      "sub": "https://%s/sub/%s" % (host, token)})
    return users

def cf_deploy(token, account_id, script_name, users):
    """Upload cloudflare/worker-50users.js via Cloudflare API. Token memory-only."""
    src = (REPO_DIR / "cloudflare" / "worker-50users.js").read_text(encoding="utf-8")
    boundary = "----svp" + secrets.token_hex(8)
    metadata = {"main_module": "worker.js", "bindings": [
        {"type": "plain_text", "name": "USERS_JSON",
         "text": json.dumps([{k: u[k] for k in ("name", "uuid", "token", "expires", "location")}
                             for u in users])}]}
    body = b""
    for name, filename, ctype, content in [
            ("metadata", None, "application/json", json.dumps(metadata).encode()),
            ("worker.js", "worker.js", "application/javascript+module", src.encode())]:
        body += ("--%s\r\nContent-Disposition: form-data; name=\"%s\"" % (boundary, name)).encode()
        if filename:
            body += ("; filename=\"%s\"" % filename).encode()
        body += ("\r\nContent-Type: %s\r\n\r\n" % ctype).encode() + content + b"\r\n"
    body += ("--%s--\r\n" % boundary).encode()
    url = ("https://api.cloudflare.com/client/v4/accounts/%s/workers/scripts/%s"
           % (account_id, script_name))
    req = urllib.request.Request(url, data=body, method="PUT", headers={
        "Authorization": "Bearer " + token,
        "Content-Type": "multipart/form-data; boundary=" + boundary})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.loads(r.read().decode())

def rest(method, url, token="", payload=None, timeout=15):
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    req = urllib.request.Request(url.rstrip("/"), data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            text = r.read().decode("utf-8", "replace")
            try:
                return r.status, json.loads(text)
            except Exception:
                return r.status, text
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", "replace")[:500]

def check_update():
    try:
        req = urllib.request.Request(
            "https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/panel.py",
            headers={"User-Agent": "secure-vpn-panel"})
        with urllib.request.urlopen(req, timeout=10) as r:
            head = r.read(4096).decode("utf-8", "replace")
        import re
        m = re.search(r'VERSION = "([0-9.]+)"', head)
        remote = m.group(1) if m else "unknown"
        return {"local": VERSION, "remote": remote, "update_available": remote != VERSION}
    except Exception as e:
        return {"local": VERSION, "remote": "unreachable", "error": str(e)}

def self_update():
    if (REPO_DIR / ".git").exists():
        p = subprocess.run(["git", "-C", str(REPO_DIR), "pull", "--ff-only"],
                           capture_output=True, text=True, timeout=120)
        return (p.stdout + p.stderr).strip()
    return "No .git folder here; rerun the one-line installer to update."


# ---------------- offline AI log doctor (no key) ----------------
# Rule-based local engine: pattern-matches known errors, explains in Persian,
# gives exact fix steps. Honestly NOT a cloud LLM; works fully offline.
AI_RULES = [
    (r"python3\d+\.dll|code execution cannot proceed.*dll|dll was not found",
     "پایتون خراب/ناقص است یا میانبر به pythonw اشتباه وصل است (python312.dll)",
     ["دستور نصب را دوباره بزن تا پایتون تعمیر و میانبرها درست شوند: irm \"https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1?v=4\" | iex",
      "میانبر قدیمی دسکتاپ را پاک کن و دوباره نصب کن",
      "دستی: پایتون را از Settings > Apps حذف و از python.org نسخه 3.12 را با tcl/tk نصب کن"]),
    (r"Unexpected token|ParserError|Missing '\(' after 'if'",
     "خطای پارس PowerShell (معمولاً BOM یا کش قدیمی فایل نصب)",
     ["پنجره PowerShell را ببند و دوباره باز کن",
      'دستور نصب را با ?v=3 بزن: irm "https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1?v=3" | iex']),
    (r"git.*(not recognized|not found|No such)", "Git نصب نیست یا در PATH نیست",
     ["winget install --id Git.Git -e", "PowerShell را دوباره باز کن و دستور نصب را تکرار کن"]),
    (r"winget.*(fail|error|0x)", "نصب با winget ناموفق بود",
     ["Microsoft Store را باز کن و App Installer را آپدیت کن",
      "یا Python/Node/Git را دستی از سایت رسمی نصب کن"]),
    (r"python.*(not recognized|not found)|No module named tkinter", "پایتون یا Tkinter نیست",
     ["winget install --id Python.Python.3.12 -e",
      "هنگام نصب دستی گزینه tcl/tk را فعال نگه دار",
      "به‌جای GUI از CLI استفاده کن: python panel.py help"]),
    (r"node.*(not recognized|not found)", "Node.js نصب نیست",
     ["winget install --id OpenJS.NodeJS.LTS -e", "ترمینال را دوباره باز کن"]),
    (r"EADDRINUSE|address already in use|port.*in use", "پورت اشغال است",
     ["برنامه‌ای که پورت را گرفته ببند یا پورت دیگری انتخاب کن",
      "ویندوز: netstat -ano | findstr :443"]),
    (r"\b401\b|unauthorized", "توکن VPS/ایجنت اشتباه است (401)",
     ["توکن را از فایل env ایجنت روی VPS دوباره کپی کن", "بدون فاصله اضافه وارد کن"]),
    (r"timed out|timeout|ETIMEDOUT|ECONNREFUSED", "سرور جواب نمی‌دهد (تایم‌اوت/اتصال رد شد)",
     ["IP/دامنه و روشن بودن VPS را چک کن",
      "ایجنت را ری‌استارت کن: sudo systemctl restart svp-agent",
      "پورت و فایروال (ufw) را بررسی کن"]),
    (r"CORS|Access-Control", "خطای CORS",
     ["SVP_CORS_ORIGINS را روی ایجنت تنظیم کن", "ایجنت را پشت HTTPS بگذار"]),
    (r"cloudflare.*(token|401|403|9109|10000)|Invalid access token",
     "توکن Cloudflare معتبر نیست یا دسترسی کم است",
     ["توکن جدید با قالب Edit Cloudflare Workers بساز", "Account ID درست را وارد کن"]),
    (r"xray.*(invalid|failed|error)|REALITY.*(invalid|key)", "کانفیگ/کلید Xray اشتباه است",
     ["کلید REALITY را با xray x25519 روی سرور بساز",
      "SNI پیش‌فرض www.speedtest.net باشد",
      "کانفیگ را با xray run -test -c config.json تست کن"]),
    (r"ENOTFOUND|getaddrinfo|DNS", "مشکل DNS/دامنه",
     ["رکورد A را چک کن؛ WireGuard باید DNS-only (خاکستری) باشد", "ipconfig /flushdns"]),
    (r"certificate|TLS|SSL|handshake", "مشکل گواهی/TLS",
     ["تاریخ سیستم را چک کن", "SSL کلادفلر را Full (Strict) بگذار"]),
    (r"permission denied|Access is denied|EACCES", "دسترسی کافی نیست",
     ["پوشه را به مسیر کاربر منتقل کن", "در صورت نیاز Run as administrator"]),
    (r"JSON.*(parse|invalid)|Unexpected end of JSON", "فایل داده JSON خراب است",
     ["پنل بکاپ .corrupt می‌گیرد و تازه شروع می‌کند", "از بکاپ قبلی Import کن"]),
]

def ai_log(text):
    import re
    hits = [{"cause_fa": c, "fix_steps_fa": f} for pat, c, f in AI_RULES
            if re.search(pat, text or "", re.I)]
    return {"engine": "offline rule-based AI assistant (no API key, no cloud LLM)",
            "found": len(hits),
            "diagnoses": hits or [{"cause_fa": "الگوی شناخته‌شده‌ای پیدا نشد",
                "fix_steps_fa": ["متن کامل خطا را بفرست", "لاگ پنل: python panel.py logs"]}]}

def ai_log_text():
    return LOG_FILE.read_text(encoding="utf-8") if LOG_FILE.exists() else ""


# ---------------- language manager (program languages only) ----------------
# Only the languages THIS program uses - not all 40 example languages.
# Core: Python (GUI/agent), Node.js/JavaScript (CLI/agent), Git (download/
# update). Editions already in repo: PHP, C#/.NET, C++ compiler.
LANGUAGES = [
    {"name": "Python", "role": "GUI + agent (core)", "cmds": ["python3", "python", "py"],
     "winget": "Python.Python.3.12", "apt": "python3 python3-tk", "brew": "python@3.12 python-tk@3.12", "pkg": "python"},
    {"name": "Node.js / JavaScript", "role": "CLI + agent (core)", "cmds": ["node"],
     "winget": "OpenJS.NodeJS.LTS", "apt": "nodejs", "brew": "node", "pkg": "nodejs"},
    {"name": "Git", "role": "download + auto-update (core)", "cmds": ["git"],
     "winget": "Git.Git", "apt": "git", "brew": "git", "pkg": "git"},
    {"name": "PHP", "role": "hosting panel edition", "cmds": ["php"],
     "winget": "PHP.PHP.8.3", "apt": "php-cli", "brew": "php", "pkg": "php"},
    {"name": "C# / .NET", "role": "CLI edition", "cmds": ["dotnet"],
     "winget": "Microsoft.DotNet.SDK.8", "apt": "dotnet-sdk-8.0", "brew": "dotnet", "pkg": ""},
    {"name": "C++ compiler", "role": "native helper edition", "cmds": ["g++", "clang++", "cl"],
     "winget": "MSYS2.MSYS2", "apt": "g++", "brew": "gcc", "pkg": "clang"},
]

def language_status():
    import shutil, platform
    rows = []
    for lang in LANGUAGES:
        found = next((shutil.which(c) for c in lang["cmds"] if shutil.which(c)), None)
        version = ""
        if found:
            try:
                q = subprocess.run([found, "--version"], capture_output=True,
                                   text=True, timeout=10)
                version = (q.stdout or q.stderr).strip().splitlines()[0][:60]
            except Exception:
                version = ""
        if platform.system() == "Windows":
            install = "winget install --id %s -e" % lang["winget"]
        elif platform.system() == "Darwin":
            install = "brew install %s" % lang["brew"]
        else:
            install = "sudo apt install -y %s" % lang["apt"]
        rows.append({"name": lang["name"], "role": lang["role"],
                     "installed": bool(found), "path": found or "",
                     "version": version, "install_command": install})
    return {"program_languages_only": True, "total": len(rows),
            "installed": sum(1 for r in rows if r["installed"]),
            "missing": [r["name"] for r in rows if not r["installed"]],
            "languages": rows,
            "note": "Only languages the program itself uses. The 40 example "
                    "clients stay in examples/clients/ and are not downloaded."}

def install_missing_languages(only_core=True):
    """Download/install missing program languages. Windows: winget.
    Other OS: return exact commands (sudo needs the user's password)."""
    import platform
    st = language_status()
    todo = [r for r in st["languages"] if not r["installed"]
            and (not only_core or "core" in r["role"])]
    if platform.system() != "Windows":
        return {"action": "run these commands", "missing": [r["name"] for r in todo],
                "commands": [r["install_command"] for r in todo]}
    results = []
    for r in todo:
        lang = next(x for x in LANGUAGES if x["name"] == r["name"])
        q = subprocess.run(["winget", "install", "--id", lang["winget"], "-e",
                            "--accept-source-agreements",
                            "--accept-package-agreements"],
                           capture_output=True, text=True, timeout=900)
        results.append({"name": r["name"], "exit": q.returncode,
                        "tail": (q.stdout + q.stderr).strip()[-300:]})
    return {"action": "winget install", "results": results,
            "status_after": language_status()}

# ---------------- CLI ----------------
HELP = """Secure VPN Panel v%s (Python) - commands:
  python panel.py                 Open graphical app
  python panel.py help            This help
  python panel.py dashboard       Counts of servers/users/plans/orders
  python panel.py version         Version
  python panel.py add-server NAME HOST [LOCATION]
  python panel.py list-servers | remove-server NAME
  python panel.py add-user NAME [LOCATION] | list-users | remove-user NAME
  python panel.py gen-uuid
  python panel.py gen-vless HOST [UUID] [SNI]     Default VLESS, SNI %s
  python panel.py gen-wireguard [NAME] [ENDPOINT]
  python panel.py sub-link HOST                   Base64 subscription of user links
  python panel.py locations       51 locations
  python panel.py tunnels35       35 tunnel models (VLESS default)
  python panel.py national        National-network split rules (JSON)
  python panel.py networkhome [HOST] [LOCATION]   Instant tunnel profile (JSON)
  python panel.py proxy HOST [UUID]               Xray client config (JSON)
  python panel.py cf-50 HOST [LOCATION]           50 users, 90-day (JSON)
  python panel.py plans | orders | sales
  python panel.py vps-health URL | vps-status URL TOKEN | vps-online URL TOKEN
  python panel.py vps-add-user URL TOKEN NAME | vps-config URL TOKEN UUID
  python panel.py logs | check-update | update | install
  python panel.py ai-log [FILE]   Offline AI log doctor, no key (Persian fixes)
  python panel.py languages       Program languages: installed/missing
  python panel.py languages install [all]  Download missing (core, or all editions)
Node.js twin:  node panel-cli.js help   (same commands)""" % (VERSION, DEFAULT_SNI)

def cli(argv):
    cmd = argv[0].lower() if argv else "gui"
    a = argv[1:]
    data = load_data()
    def out(x):
        print(x if isinstance(x, str) else json.dumps(x, ensure_ascii=False, indent=2))
    if cmd in ("help", "-h", "--help"):
        print(HELP)
    elif cmd == "version":
        print(VERSION)
    elif cmd == "dashboard":
        out({k: len(data[k]) for k in ("servers", "users", "plans", "orders")} | {"version": VERSION})
    elif cmd == "add-server":
        s = {"name": a[0], "host": a[1], "location": a[2] if len(a) > 2 else LOCATIONS[0]}
        data["servers"] = [x for x in data["servers"] if x.get("name") != s["name"]] + [s]
        save_data(data); out(s)
    elif cmd == "list-servers":
        out(data["servers"])
    elif cmd == "remove-server":
        data["servers"] = [x for x in data["servers"] if x.get("name") != a[0]]
        save_data(data); print("removed", a[0])
    elif cmd == "add-user":
        u = {"name": a[0], "uuid": gen_uuid(),
             "location": a[1] if len(a) > 1 else LOCATIONS[0],
             "expires": (datetime.now(timezone.utc) + timedelta(days=30)).date().isoformat()}
        data["users"] = [x for x in data["users"] if x.get("name") != u["name"]] + [u]
        save_data(data); out(u)
    elif cmd == "list-users":
        out(data["users"])
    elif cmd == "remove-user":
        data["users"] = [x for x in data["users"] if x.get("name") != a[0]]
        save_data(data); print("removed", a[0])
    elif cmd == "gen-uuid":
        print(gen_uuid())
    elif cmd == "gen-vless":
        print(vless_link(a[0], a[1] if len(a) > 1 else None,
                         sni=a[2] if len(a) > 2 else DEFAULT_SNI))
    elif cmd == "gen-wireguard":
        print(wireguard_config(a[0] if a else "user", endpoint=a[1] if len(a) > 1 else "vpn.example.com:51820"))
    elif cmd == "sub-link":
        links = [vless_link(a[0], u.get("uuid"), name=u.get("name", "user")) for u in data["users"]]
        print(base64.b64encode("\n".join(links).encode()).decode())
    elif cmd == "locations":
        print("\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(LOCATIONS)))
    elif cmd == "tunnels35":
        print("\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(TUNNELS35)))
    elif cmd == "national":
        out(national_rules())
    elif cmd == "networkhome":
        out(networkhome(a[0] if a else "vpn.example.com",
                        location=a[1] if len(a) > 1 else LOCATIONS[0]))
    elif cmd == "proxy":
        out(xray_client_config(a[0], a[1] if len(a) > 1 else None))
    elif cmd == "cf-50":
        out(cf50_users(a[0], a[1] if len(a) > 1 else LOCATIONS[0]))
    elif cmd == "plans":
        out(data["plans"])
    elif cmd == "orders":
        out(data["orders"])
    elif cmd == "sales":
        total = sum(float(o.get("amount", 0) or 0) for o in data["orders"]
                    if o.get("status") in ("paid", "active"))
        out({"plans": len(data["plans"]), "orders": len(data["orders"]), "revenue": total})
    elif cmd == "vps-health":
        out(rest("GET", a[0] + "/api/health")[1])
    elif cmd == "vps-status":
        out(rest("GET", a[0] + "/api/status", a[1])[1])
    elif cmd == "vps-online":
        out(rest("GET", a[0] + "/api/online", a[1])[1])
    elif cmd == "vps-add-user":
        out(rest("POST", a[0] + "/api/online-users", a[1], {"name": a[2]})[1])
    elif cmd == "vps-config":
        out(rest("GET", a[0] + "/api/online-users/%s/config" % a[2], a[1])[1])
    elif cmd == "logs":
        print(LOG_FILE.read_text(encoding="utf-8") if LOG_FILE.exists() else "(no logs)")
    elif cmd == "ai-log":
        text = " ".join(a)
        if a and Path(a[0]).exists():
            text = Path(a[0]).read_text(encoding="utf-8", errors="replace")
        out(ai_log(text or ai_log_text()))
    elif cmd == "languages":
        if a and a[0] == "install":
            out(install_missing_languages(only_core=not (len(a) > 1 and a[1] == "all")))
        else:
            out(language_status())
    elif cmd == "check-update":
        out(check_update())
    elif cmd in ("update", "self-update"):
        print(self_update())
    elif cmd == "install":
        print("Windows one-line install (PowerShell):")
        print("irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex")
    else:
        print("Unknown command:", cmd); print(HELP); return 2
    log("cli " + cmd)
    return 0

# ---------------- GUI (Tkinter) ----------------
def gui():
    try:
        import tkinter as tk
        from tkinter import ttk, messagebox
    except Exception as e:
        print("Tkinter unavailable (%s). Use CLI: python panel.py help" % e)
        return 1
    data = load_data()
    root = tk.Tk()
    root.title("Secure VPN Panel v%s - پنل VPN" % VERSION)
    root.geometry("980x640")
    style = ttk.Style(root)
    try:
        style.theme_use("clam")
    except Exception:
        pass
    nb = ttk.Notebook(root)
    nb.pack(fill="both", expand=True)
    status = tk.StringVar(value="v%s | VLESS default | SNI %s" % (VERSION, DEFAULT_SNI))
    ttk.Label(root, textvariable=status).pack(fill="x")

    def tab(title):
        f = ttk.Frame(nb); nb.add(f, text=title); return f
    def output(parent, row=10):
        t = tk.Text(parent, height=16, wrap="word")
        t.grid(row=row, column=0, columnspan=4, sticky="nsew", padx=6, pady=6)
        parent.rowconfigure(row, weight=1); parent.columnconfigure(1, weight=1)
        return t
    def show(t, x):
        t.delete("1.0", "end")
        t.insert("end", x if isinstance(x, str) else json.dumps(x, ensure_ascii=False, indent=2))
    def field(parent, row, label, default=""):
        ttk.Label(parent, text=label).grid(row=row, column=0, sticky="e", padx=6, pady=3)
        e = ttk.Entry(parent, width=52); e.insert(0, default)
        e.grid(row=row, column=1, sticky="ew", padx=6, pady=3)
        return e
    def loc_combo(parent, row):
        ttk.Label(parent, text="Location / لوکیشن").grid(row=row, column=0, sticky="e", padx=6, pady=3)
        c = ttk.Combobox(parent, values=LOCATIONS, width=50); c.set(LOCATIONS[0])
        c.grid(row=row, column=1, sticky="ew", padx=6, pady=3)
        return c

    # Dashboard
    f = tab("Dashboard داشبورد"); t = output(f, 3)
    def refresh_dash():
        d = load_data()
        show(t, {"version": VERSION, "servers": len(d["servers"]), "users": len(d["users"]),
                 "plans": len(d["plans"]), "orders": len(d["orders"]),
                 "protocol_default": "VLESS", "sni": DEFAULT_SNI,
                 "note": "Real VPN exit needs your VPS or Cloudflare Worker origin."})
    ttk.Button(f, text="Refresh تازه‌سازی", command=refresh_dash).grid(row=0, column=1, pady=6)
    ttk.Button(f, text="Check update بررسی آپدیت",
               command=lambda: show(t, check_update())).grid(row=1, column=1, pady=6)
    ttk.Button(f, text="Auto-update آپدیت خودکار",
               command=lambda: show(t, self_update())).grid(row=2, column=1, pady=6)
    refresh_dash()

    # Users / Servers
    for title, key in (("Users کاربرها", "users"), ("Servers سرورها", "servers")):
        f = tab(title); name = field(f, 0, "Name نام")
        host = field(f, 1, "Host هاست", "vpn.example.com") if key == "servers" else None
        loc = loc_combo(f, 2); t = output(f, 5)
        def add(key=key, name=name, host=host, loc=loc, t=t):
            d = load_data(); item = {"name": name.get().strip() or "item",
                                     "location": loc.get()}
            if key == "users":
                item.update({"uuid": gen_uuid(), "expires":
                             (datetime.now(timezone.utc) + timedelta(days=30)).date().isoformat()})
            else:
                item["host"] = host.get().strip()
            d[key] = [x for x in d[key] if x.get("name") != item["name"]] + [item]
            save_data(d); show(t, d[key]); log("gui add " + key)
        def lst(key=key, t=t):
            show(t, load_data()[key])
        def rem(key=key, name=name, t=t):
            d = load_data(); d[key] = [x for x in d[key] if x.get("name") != name.get().strip()]
            save_data(d); show(t, d[key])
        ttk.Button(f, text="Add افزودن", command=add).grid(row=3, column=1, pady=4)
        ttk.Button(f, text="List لیست", command=lst).grid(row=4, column=0, pady=4)
        ttk.Button(f, text="Remove حذف", command=rem).grid(row=4, column=1, pady=4)

    # VLESS / WireGuard / Subscription
    f = tab("VLESS"); host = field(f, 0, "Host هاست", "vpn.example.com")
    uid = field(f, 1, "UUID", gen_uuid()); sni = field(f, 2, "SNI", DEFAULT_SNI)
    t = output(f, 5)
    ttk.Button(f, text="Generate VLESS ساخت لینک",
               command=lambda: show(t, vless_link(host.get(), uid.get() or None, sni=sni.get()))
               ).grid(row=3, column=1, pady=4)
    ttk.Button(f, text="New UUID", command=lambda: (uid.delete(0, "end"), uid.insert(0, gen_uuid()))
               ).grid(row=4, column=1, pady=4)
    ttk.Button(f, text="Copy کپی", command=lambda: (root.clipboard_clear(),
               root.clipboard_append(t.get("1.0", "end").strip()))).grid(row=4, column=0, pady=4)

    f = tab("WireGuard"); nm = field(f, 0, "Name نام", "user")
    ep = field(f, 1, "Endpoint", "vpn.example.com:51820"); t = output(f, 4)
    ttk.Button(f, text="Generate config ساخت کانفیگ",
               command=lambda: show(t, wireguard_config(nm.get(), endpoint=ep.get()))
               ).grid(row=2, column=1, pady=4)

    f = tab("Subscription ساب"); host = field(f, 0, "Host هاست", "vpn.example.com"); t = output(f, 3)
    def make_sub():
        d = load_data()
        links = [vless_link(host.get(), u.get("uuid"), name=u.get("name", "user")) for u in d["users"]]
        show(t, base64.b64encode("\n".join(links).encode()).decode() or "(no users)")
    ttk.Button(f, text="Build subscription ساخت ساب", command=make_sub).grid(row=1, column=1, pady=4)

    # Sales
    f = tab("Sales فروش"); t = output(f, 2)
    ttk.Button(f, text="Sales summary گزارش فروش", command=lambda: show(t, {
        "plans": load_data()["plans"], "orders": load_data()["orders"]})).grid(row=0, column=1, pady=6)

    # VPS Online
    f = tab("VPS Online"); url = field(f, 0, "Agent URL", "https://agent.example.com")
    tok = field(f, 1, "Token توکن"); tok.config(show="*")
    nm = field(f, 2, "New user کاربر جدید", "user1"); t = output(f, 7)
    def vps(path, method="GET", payload=None):
        def run():
            try:
                show(t, rest(method, url.get().rstrip("/") + path, tok.get(), payload)[1])
            except Exception as e:
                show(t, "Error: %s" % e)
        threading.Thread(target=run, daemon=True).start()
    for i, (label, fn) in enumerate([
            ("Health سلامت", lambda: vps("/api/health")),
            ("Status وضعیت", lambda: vps("/api/status")),
            ("Online آنلاین‌ها", lambda: vps("/api/online")),
            ("Pull all کشیدن همه", lambda: vps("/api/online-users")),
            ("Create online user ساخت کاربر آنلاین",
             lambda: vps("/api/online-users", "POST", {"name": nm.get()}))]):
        ttk.Button(f, text=label, command=fn).grid(row=3 + i // 2, column=i % 2, pady=3, padx=6)

    # Cloudflare 50
    f = tab("Cloudflare 50"); cftok = field(f, 0, "CF API Token"); cftok.config(show="*")
    acct = field(f, 1, "Account ID"); script = field(f, 2, "Worker name", "secure-vpn-panel")
    cfhost = field(f, 3, "Worker host", "secure-vpn-panel.name.workers.dev")
    loc = loc_combo(f, 4); t = output(f, 8)
    def cf_build(deploy=False):
        users = cf50_users(cfhost.get().strip(), loc.get())
        d = load_data(); d["settings"]["cf50"] = users; save_data(d)
        if not deploy:
            show(t, users); return
        def run():
            try:
                res = cf_deploy(cftok.get().strip(), acct.get().strip(), script.get().strip(), users)
                show(t, {"deploy": res, "users": users})
            except Exception as e:
                show(t, "Deploy error: %s\nUsers were still generated locally." % e)
        threading.Thread(target=run, daemon=True).start()
    ttk.Button(f, text="Generate 50 users (90-day) ساخت ۵۰ کاربر",
               command=lambda: cf_build(False)).grid(row=5, column=1, pady=4)
    ttk.Button(f, text="Build Worker on Cloudflare ساخت ورکر",
               command=lambda: cf_build(True)).grid(row=6, column=1, pady=4)
    ttk.Label(f, text="Token memory-only, never saved. Free Worker limits + ToS apply; "
                      "90-day = config validity, not a CF guarantee.").grid(row=7, column=1)

    # NetworkHome + tunnels + national
    f = tab("NetworkHome"); host = field(f, 0, "Host هاست", "vpn.example.com")
    loc = loc_combo(f, 1); t = output(f, 5)
    ttk.Button(f, text="Instant tunnel تانل لحظه‌ای",
               command=lambda: show(t, networkhome(host.get(), location=loc.get()))
               ).grid(row=2, column=1, pady=4)
    ttk.Button(f, text="National-net rules نت ملی",
               command=lambda: show(t, national_rules())).grid(row=3, column=1, pady=4)
    ttk.Button(f, text="Proxy Xray config پروکسی",
               command=lambda: show(t, xray_client_config(host.get()))).grid(row=4, column=1, pady=4)

    f = tab("Tunnels 35 تانل‌ها"); t = output(f, 2)
    show(t, "\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(TUNNELS35)))
    ttk.Label(f, text="Auto model: VLESS+REALITY (default)").grid(row=0, column=1, pady=6)

    f = tab("Locations لوکیشن‌ها"); t = output(f, 1)
    show(t, "\n".join("%d. %s" % (i + 1, x) for i, x in enumerate(LOCATIONS)))

    # Real terminal
    f = tab("Terminal ترمینال")
    tout = tk.Text(f, height=20, bg="#111111", fg="#00ff88", insertbackground="#00ff88")
    tout.grid(row=0, column=0, columnspan=3, sticky="nsew", padx=6, pady=6)
    f.rowconfigure(0, weight=1); f.columnconfigure(0, weight=1)
    tin = ttk.Entry(f, width=90); tin.grid(row=1, column=0, sticky="ew", padx=6, pady=6)
    history, hpos = [], [0]
    def run_cmd(cmd=None):
        cmd = (cmd or tin.get()).strip()
        if not cmd:
            return
        history.append(cmd); hpos[0] = len(history)
        tout.insert("end", "\n$ %s\n" % cmd); tin.delete(0, "end")
        def work():
            try:
                p = subprocess.run(cmd, shell=True, cwd=str(REPO_DIR),
                                   capture_output=True, text=True, timeout=120)
                out = (p.stdout or "") + (p.stderr or "") + "\n[exit %d]\n" % p.returncode
            except Exception as e:
                out = "Error: %s\n" % e
            root.after(0, lambda: (tout.insert("end", out), tout.see("end")))
        threading.Thread(target=work, daemon=True).start()
    ttk.Button(f, text="Run اجرا", command=lambda: run_cmd()).grid(row=1, column=1, padx=4)
    ttk.Button(f, text="Clear پاک", command=lambda: tout.delete("1.0", "end")).grid(row=1, column=2, padx=4)
    tin.bind("<Return>", lambda e: run_cmd())
    def hist(e, delta):
        if history:
            hpos[0] = max(0, min(len(history) - 1, hpos[0] + delta))
            tin.delete(0, "end"); tin.insert(0, history[hpos[0]])
    tin.bind("<Up>", lambda e: hist(e, -1)); tin.bind("<Down>", lambda e: hist(e, 1))
    for i, q in enumerate(["python panel.py help", "python panel.py dashboard",
                           "python panel.py gen-uuid", "node panel-cli.js help"]):
        ttk.Button(f, text=q, command=lambda q=q: run_cmd(q)).grid(row=2, column=i % 3, pady=3, padx=4)


    f = tab("Languages زبان‌های برنامه")
    t = output(f, 4)
    def lang_show():
        st = language_status()
        lines = ["فقط زبان‌های خود برنامه (%d از %d نصب است)" % (st["installed"], st["total"])]
        for r in st["languages"]:
            lines.append("%s %s - %s %s" % ("OK " if r["installed"] else "MISS",
                         r["name"], r["role"], r["version"]))
            if not r["installed"]:
                lines.append("     install: " + r["install_command"])
        show(t, "\n".join(lines))
    def lang_install(all_editions=False):
        show(t, "در حال دانلود/نصب زبان‌های گمشده... (ممکن است چند دقیقه طول بکشد)")
        def work():
            res = install_missing_languages(only_core=not all_editions)
            root.after(0, lambda: (show(t, res), lang_show()))
        threading.Thread(target=work, daemon=True).start()
    ttk.Button(f, text="Check بررسی", command=lang_show).grid(row=0, column=1, pady=4)
    ttk.Button(f, text="Download missing دانلود گمشده‌ها (اصلی)",
               command=lambda: lang_install(False)).grid(row=1, column=1, pady=4)
    ttk.Button(f, text="Download all editions دانلود همه نسخه‌ها",
               command=lambda: lang_install(True)).grid(row=2, column=1, pady=4)
    lang_show()

    f = tab("AI رفع لاگ")
    ain = tk.Text(f, height=9, wrap="word")
    ain.grid(row=0, column=0, columnspan=4, sticky="nsew", padx=6, pady=6)
    ain.insert("end", "متن خطا/لاگ را اینجا بچسبان یا دکمه خواندن خودکار لاگ را بزن")
    t = output(f, 3)
    def ai_run(auto=False):
        text = ai_log_text() if auto else ain.get("1.0", "end")
        res = ai_log(text)
        lines = ["هوش مصنوعی آفلاین رفع لاگ (بدون کلید، بدون ابر) - %d مورد پیدا شد" % res["found"]]
        for d in res["diagnoses"]:
            lines.append("\nعلت: " + d["cause_fa"])
            lines += ["  %d. %s" % (i + 1, x) for i, x in enumerate(d["fix_steps_fa"])]
        show(t, "\n".join(lines))
    ttk.Button(f, text="تشخیص و رفع خطا", command=lambda: ai_run(False)).grid(row=1, column=1, pady=4)
    ttk.Button(f, text="خواندن خودکار لاگ پنل", command=lambda: ai_run(True)).grid(row=2, column=1, pady=4)

    f = tab("Logs لاگ"); t = output(f, 2)
    ttk.Button(f, text="Show logs", command=lambda: show(
        t, LOG_FILE.read_text(encoding="utf-8") if LOG_FILE.exists() else "(no logs)")
        ).grid(row=0, column=1, pady=6)
    f = tab("Help راهنما"); t = output(f, 1); show(t, HELP)

    def auto_check():
        res = check_update()
        if res.get("update_available"):
            status.set("Update available: v%s (you have v%s) - Dashboard > Auto-update"
                       % (res["remote"], VERSION))
    threading.Thread(target=auto_check, daemon=True).start()
    log("gui start")
    root.mainloop()
    return 0

if __name__ == "__main__":
    args = sys.argv[1:]
    if not args or args[0].lower() == "gui":
        sys.exit(gui())
    sys.exit(cli(args))
