#!/usr/bin/env node
// Secure VPN Panel v2.5.1 - Node.js CLI (zero dependencies).
// Twin of panel.py CLI; same data file. Default protocol: VLESS.
"use strict";
const fs = require("fs"), os = require("os"), path = require("path"),
  crypto = require("crypto"), { execFileSync } = require("child_process");
const VERSION = "2.5.1", DEFAULT_SNI = "www.speedtest.net";
const DATA_DIR = process.env.SVP_DATA_DIR || path.join(os.homedir(), "secure-vpn-panel-data");
const DATA_FILE = path.join(DATA_DIR, "panel-data.json");
const LOCATIONS = ["Germany - Frankfurt","Germany - Berlin","Netherlands - Amsterdam","France - Paris","UK - London","Finland - Helsinki","Sweden - Stockholm","Poland - Warsaw","Austria - Vienna","Switzerland - Zurich","Spain - Madrid","Italy - Milan","Norway - Oslo","Denmark - Copenhagen","Ireland - Dublin","Belgium - Brussels","Czechia - Prague","Turkey - Istanbul","UAE - Dubai","Qatar - Doha","Saudi Arabia - Riyadh","Israel - Tel Aviv","Singapore - Singapore","Japan - Tokyo","South Korea - Seoul","Hong Kong - Hong Kong","Taiwan - Taipei","India - Mumbai","Indonesia - Jakarta","Malaysia - Kuala Lumpur","Thailand - Bangkok","Vietnam - Ho Chi Minh","Philippines - Manila","Australia - Sydney","New Zealand - Auckland","USA - New York","USA - Los Angeles","USA - Chicago","USA - Dallas","USA - Seattle","USA - Miami","Canada - Toronto","Canada - Vancouver","Brazil - Sao Paulo","Mexico - Mexico City","Chile - Santiago","South Africa - Johannesburg","Egypt - Cairo","Nigeria - Lagos","Kenya - Nairobi","Iran - Tehran (domestic)"];
const TUNNELS35 = ["VLESS+REALITY (default)","VLESS+WS+TLS","VLESS+gRPC","VLESS+XHTTP","VLESS+HTTPUpgrade","VLESS+QUIC","VMess+WS+TLS","VMess+gRPC","Trojan+TLS","Trojan+WS","Shadowsocks 2022","Shadowsocks+plugin","Hysteria2","TUIC v5","WireGuard","AmneziaWG","OpenVPN UDP","OpenVPN TCP 443","IKEv2/IPsec","L2TP/IPsec","SSTP","SSH SOCKS5","SSH local forward","SSH remote forward","wstunnel WS","FRP reverse","Cloudflare Tunnel","Cloudflare Worker VLESS-WS","Xray KCP","Xray mKCP+seed","DNS tunnel (iodine)","ICMP tunnel","NaiveProxy","Juicity","ShadowTLS"];

function load() {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  const base = { servers: [], users: [], plans: [], orders: [], settings: {} };
  try {
    const d = JSON.parse(fs.readFileSync(DATA_FILE, "utf8").replace(/^\uFEFF/, ""));
    for (const k of Object.keys(base)) if (typeof d[k] === typeof base[k]) base[k] = d[k];
    return base;
  } catch { return base; }
}
function save(d) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
  fs.writeFileSync(DATA_FILE + ".tmp", JSON.stringify(d, null, 2), "utf8");
  fs.renameSync(DATA_FILE + ".tmp", DATA_FILE);
}
const out = x => console.log(typeof x === "string" ? x : JSON.stringify(x, null, 2));
const genUuid = () => crypto.randomUUID();
function vlessLink(host, uid, sni, name) {
  uid = uid || genUuid(); sni = sni || DEFAULT_SNI; name = name || "SecureVPN";
  const q = new URLSearchParams({ encryption: "none", security: "reality", sni,
    fp: "chrome", type: "tcp", flow: "xtls-rprx-vision",
    pbk: "REPLACE_WITH_REALITY_PUBLIC_KEY", sid: "0123abcd" });
  return `vless://${uid}@${host}:443?${q}#${encodeURIComponent(name)}`;
}
function cf50(host, location) {
  location = location || LOCATIONS[0];
  const expires = new Date(Date.now() + 90 * 864e5).toISOString().slice(0, 10);
  return Array.from({ length: 50 }, (_, i) => {
    const uid = genUuid(), token = crypto.randomBytes(18).toString("base64url");
    const q = new URLSearchParams({ encryption: "none", security: "tls", sni: host,
      type: "ws", host, path: "/vless/" + uid });
    return { name: "user" + String(i + 1).padStart(2, "0"), uuid: uid, token, expires,
      location, traffic: "unlimited",
      link: `vless://${uid}@${host}:443?${q}#${encodeURIComponent(location + " 90d")}`,
      sub: `https://${host}/sub/${token}` };
  });
}
// Offline AI log doctor (rule-based, no API key, no cloud) - twin of panel.py ai-log
const AI_RULES = [
  [/python3\d+\.dll|code execution cannot proceed.*dll|dll was not found/i, "پایتون خراب/ناقص است یا میانبر به pythonw اشتباه وصل است (python312.dll)",
   ["دستور نصب را دوباره بزن تا پایتون تعمیر شود: irm \"https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1?v=4\" | iex",
    "میانبر قدیمی دسکتاپ را پاک کن و دوباره نصب کن",
    "دستی: پایتون را از Settings > Apps حذف و از python.org نسخه 3.12 را با tcl/tk نصب کن"]],
  [/Unexpected token|ParserError|Missing '\(' after 'if'/i, "خطای پارس PowerShell (معمولاً BOM یا کش قدیمی فایل نصب)",
   ["پنجره PowerShell را ببند و دوباره باز کن", "دستور نصب را با ?v=3 بزن تا کش دور زده شود: irm \"https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1?v=3\" | iex"]],
  [/git.*(not recognized|not found|No such)/i, "Git نصب نیست یا در PATH نیست",
   ["winget install --id Git.Git -e", "PowerShell را دوباره باز کن و دستور نصب را تکرار کن"]],
  [/winget.*(fail|error|0x)/i, "نصب با winget ناموفق بود",
   ["Microsoft Store را باز کن و App Installer را آپدیت کن", "یا Python/Node/Git را دستی از سایت رسمی نصب کن و دوباره دستور نصب را بزن"]],
  [/python.*(not recognized|not found)|No module named tkinter/i, "پایتون یا Tkinter نیست",
   ["winget install --id Python.Python.3.12 -e", "هنگام نصب دستی گزینه tcl/tk را فعال نگه دار", "به‌جای GUI می‌توانی از CLI استفاده کنی: python panel.py help"]],
  [/node.*(not recognized|not found)/i, "Node.js نصب نیست",
   ["winget install --id OpenJS.NodeJS.LTS -e", "ترمینال را دوباره باز کن: node panel-cli.js help"]],
  [/EADDRINUSE|address already in use|port.*in use/i, "پورت اشغال است",
   ["برنامه‌ای که پورت را گرفته ببند یا پورت دیگری انتخاب کن", "ویندوز: netstat -ano | findstr :443"]],
  [/\b401\b|unauthorized/i, "توکن VPS/ایجنت اشتباه است (401)",
   ["توکن را از فایل env ایجنت روی VPS دوباره کپی کن", "بدون فاصله اضافه وارد کن؛ توکن در پنل ذخیره نمی‌شود"]],
  [/timed out|timeout|ETIMEDOUT|ECONNREFUSED/i, "سرور جواب نمی‌دهد (تایم‌اوت/اتصال رد شد)",
   ["IP/دامنه و روشن بودن VPS را چک کن", "ایجنت را روی VPS ری‌استارت کن: sudo systemctl restart svp-agent", "پورت و فایروال (ufw) را بررسی کن"]],
  [/CORS|Access-Control/i, "خطای CORS مرورگر/پنل",
   ["SVP_CORS_ORIGINS را روی ایجنت تنظیم کن", "ایجنت را پشت HTTPS (Caddy/Nginx) بگذار"]],
  [/cloudflare.*(token|401|403|9109|10000)|Invalid access token/i, "توکن Cloudflare معتبر نیست یا دسترسی کم است",
   ["توکن جدید با قالب Edit Cloudflare Workers بساز", "Account ID درست را وارد کن"]],
  [/xray.*(invalid|failed|error)|REALITY.*(invalid|key)/i, "کانفیگ/کلید Xray اشتباه است",
   ["کلید REALITY را با xray x25519 روی سرور بساز", "SNI پیش‌فرض www.speedtest.net و dest همان دامنه:443 باشد", "کانفیگ را با xray run -test -c config.json تست کن"]],
  [/ENOTFOUND|getaddrinfo|DNS/i, "مشکل DNS/دامنه",
   ["رکورد A دامنه را چک کن؛ برای WireGuard رکورد باید DNS-only (خاکستری) باشد", "ipconfig /flushdns"]],
  [/certificate|TLS|SSL|handshake/i, "مشکل گواهی/TLS",
   ["تاریخ سیستم را چک کن", "در Cloudflare حالت SSL را Full (Strict) بگذار و گواهی سرور را تمدید کن"]],
  [/permission denied|Access is denied|EACCES/i, "دسترسی کافی نیست",
   ["پوشه را به مسیر کاربر منتقل کن", "در صورت نیاز PowerShell را Run as administrator باز کن"]],
  [/JSON.*(parse|invalid)|Unexpected end of JSON/i, "فایل داده JSON خراب است",
   ["پنل خودش بکاپ .corrupt می‌گیرد و تازه شروع می‌کند", "از بکاپ JSON قبلی Import کن"]],
];
function aiLog(text) {
  const hits = AI_RULES.filter(([re]) => re.test(text))
    .map(([, cause, fix]) => ({ cause_fa: cause, fix_steps_fa: fix }));
  return { engine: "offline rule-based AI assistant (no API key, no cloud LLM)",
    found: hits.length, diagnoses: hits.length ? hits :
      [{ cause_fa: "الگوی شناخته‌شده‌ای پیدا نشد",
         fix_steps_fa: ["متن کامل خطا را بفرست", "لاگ پنل: python panel.py logs"] }] };
}
async function rest(method, url, token, payload) {
  const r = await fetch(url, { method, headers: { "Content-Type": "application/json",
    ...(token ? { Authorization: "Bearer " + token } : {}) },
    body: payload ? JSON.stringify(payload) : undefined });
  const t = await r.text();
  try { return JSON.parse(t); } catch { return t; }
}

// Language manager: ONLY languages the program itself uses (not 40 examples)
const LANGUAGES = [
  { name: "Python", role: "GUI + agent (core)", cmds: ["python3", "python", "py"],
    winget: "Python.Python.3.12", apt: "python3 python3-tk", brew: "python@3.12 python-tk@3.12" },
  { name: "Node.js / JavaScript", role: "CLI + agent (core)", cmds: ["node"],
    winget: "OpenJS.NodeJS.LTS", apt: "nodejs", brew: "node" },
  { name: "Git", role: "download + auto-update (core)", cmds: ["git"],
    winget: "Git.Git", apt: "git", brew: "git" },
  { name: "PHP", role: "hosting panel edition", cmds: ["php"],
    winget: "PHP.PHP.8.3", apt: "php-cli", brew: "php" },
  { name: "C# / .NET", role: "CLI edition", cmds: ["dotnet"],
    winget: "Microsoft.DotNet.SDK.8", apt: "dotnet-sdk-8.0", brew: "dotnet" },
  { name: "C++ compiler", role: "native helper edition", cmds: ["g++", "clang++", "cl"],
    winget: "MSYS2.MSYS2", apt: "g++", brew: "gcc" },
];
function which(cmd) {
  try {
    const q = execFileSync(process.platform === "win32" ? "where" : "which",
      [cmd], { encoding: "utf8", timeout: 10000 });
    return q.trim().split(/\r?\n/)[0] || null;
  } catch { return null; }
}
function languageStatus() {
  const rows = LANGUAGES.map(lang => {
    const found = lang.cmds.map(which).find(Boolean) || null;
    let version = "";
    if (found) {
      try { version = execFileSync(found, ["--version"], { encoding: "utf8", timeout: 10000 })
        .trim().split(/\r?\n/)[0].slice(0, 60); } catch {}
    }
    const install = process.platform === "win32"
      ? `winget install --id ${lang.winget} -e`
      : process.platform === "darwin" ? `brew install ${lang.brew}`
      : `sudo apt install -y ${lang.apt}`;
    return { name: lang.name, role: lang.role, installed: !!found,
      path: found || "", version, install_command: install };
  });
  return { program_languages_only: true, total: rows.length,
    installed: rows.filter(r => r.installed).length,
    missing: rows.filter(r => !r.installed).map(r => r.name), languages: rows,
    note: "Only languages the program itself uses. The 40 example clients stay in examples/clients/ and are not downloaded." };
}
function installMissingLanguages(onlyCore = true) {
  const todo = languageStatus().languages.filter(r => !r.installed &&
    (!onlyCore || r.role.includes("core")));
  if (process.platform !== "win32")
    return { action: "run these commands", missing: todo.map(r => r.name),
      commands: todo.map(r => r.install_command) };
  const results = todo.map(r => {
    const lang = LANGUAGES.find(x => x.name === r.name);
    try {
      const o = execFileSync("winget", ["install", "--id", lang.winget, "-e",
        "--accept-source-agreements", "--accept-package-agreements"],
        { encoding: "utf8", timeout: 900000 });
      return { name: r.name, exit: 0, tail: o.trim().slice(-300) };
    } catch (e) {
      return { name: r.name, exit: e.status ?? 1,
        tail: String(e.stdout || e.message).trim().slice(-300) };
    }
  });
  return { action: "winget install", results, status_after: languageStatus() };
}
const HELP = `Secure VPN Panel v${VERSION} (Node.js) - commands:
  node panel-cli.js help | dashboard | version
  node panel-cli.js add-server NAME HOST [LOCATION] | list-servers | remove-server NAME
  node panel-cli.js add-user NAME [LOCATION] | list-users | remove-user NAME
  node panel-cli.js gen-uuid | gen-vless HOST [UUID] [SNI]
  node panel-cli.js locations | tunnels35 | national | networkhome [HOST]
  node panel-cli.js cf-50 HOST [LOCATION]   50 users, 90-day
  node panel-cli.js plans | orders | sales | logs
  node panel-cli.js vps-health URL | vps-status URL TOKEN | vps-online URL TOKEN
  node panel-cli.js vps-add-user URL TOKEN NAME | vps-config URL TOKEN UUID
  node panel-cli.js ai-log [FILE]   Offline AI log doctor (no key)
  node panel-cli.js languages       Program languages: installed/missing
  node panel-cli.js languages install [all]  Download missing (core/all)
  node panel-cli.js check-update | update | install
Python twin / GUI:  python panel.py help   |   python panel.py`;

async function main() {
  const [cmd, ...a] = process.argv.slice(2);
  const data = load();
  switch ((cmd || "help").toLowerCase()) {
    case "help": case "-h": console.log(HELP); break;
    case "version": console.log(VERSION); break;
    case "dashboard": out({ servers: data.servers.length, users: data.users.length,
      plans: data.plans.length, orders: data.orders.length, version: VERSION }); break;
    case "add-server": { const s = { name: a[0], host: a[1], location: a[2] || LOCATIONS[0] };
      data.servers = data.servers.filter(x => x.name !== s.name).concat(s); save(data); out(s); break; }
    case "list-servers": out(data.servers); break;
    case "remove-server": data.servers = data.servers.filter(x => x.name !== a[0]);
      save(data); console.log("removed", a[0]); break;
    case "add-user": { const u = { name: a[0], uuid: genUuid(), location: a[1] || LOCATIONS[0],
        expires: new Date(Date.now() + 30 * 864e5).toISOString().slice(0, 10) };
      data.users = data.users.filter(x => x.name !== u.name).concat(u); save(data); out(u); break; }
    case "list-users": out(data.users); break;
    case "remove-user": data.users = data.users.filter(x => x.name !== a[0]);
      save(data); console.log("removed", a[0]); break;
    case "gen-uuid": console.log(genUuid()); break;
    case "gen-vless": console.log(vlessLink(a[0], a[1], a[2])); break;
    case "locations": console.log(LOCATIONS.map((x, i) => `${i + 1}. ${x}`).join("\n")); break;
    case "tunnels35": console.log(TUNNELS35.map((x, i) => `${i + 1}. ${x}`).join("\n")); break;
    case "national": out({ direct_domains: ["domain:.ir", "geosite:category-ir", "geosite:private"],
      direct_ips: ["geoip:ir", "geoip:private"],
      note: "Domestic direct, rest via VLESS proxy." }); break;
    case "networkhome": { const host = a[0] || "vpn.example.com", uid = genUuid();
      out({ feature: "NetworkHome", mode: "instant-tunnel", protocol: "vless",
        model: TUNNELS35[0], uuid: uid, link: vlessLink(host, uid, DEFAULT_SNI, "NetworkHome") }); break; }
    case "cf-50": out(cf50(a[0], a[1])); break;
    case "plans": out(data.plans); break;
    case "orders": out(data.orders); break;
    case "sales": out({ plans: data.plans.length, orders: data.orders.length,
      revenue: data.orders.filter(o => ["paid", "active"].includes(o.status))
        .reduce((s, o) => s + (Number(o.amount) || 0), 0) }); break;
    case "logs": { const f = path.join(DATA_DIR, "panel.log");
      console.log(fs.existsSync(f) ? fs.readFileSync(f, "utf8") : "(no logs)"); break; }
    case "ai-log": { let text = a.join(" ");
      if (a[0] && fs.existsSync(a[0])) text = fs.readFileSync(a[0], "utf8");
      if (!text) { const f = path.join(DATA_DIR, "panel.log");
        text = fs.existsSync(f) ? fs.readFileSync(f, "utf8") : ""; }
      out(aiLog(text)); break; }
    case "languages":
      out(a[0] === "install" ? installMissingLanguages(a[1] !== "all") : languageStatus());
      break;
    case "vps-health": out(await rest("GET", a[0] + "/api/health")); break;
    case "vps-status": out(await rest("GET", a[0] + "/api/status", a[1])); break;
    case "vps-online": out(await rest("GET", a[0] + "/api/online", a[1])); break;
    case "vps-add-user": out(await rest("POST", a[0] + "/api/online-users", a[1], { name: a[2] })); break;
    case "vps-config": out(await rest("GET", `${a[0]}/api/online-users/${a[2]}/config`, a[1])); break;
    case "check-update": { const r = await fetch(
        "https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/panel-cli.js");
      const m = (await r.text()).match(/VERSION = "([0-9.]+)"/);
      out({ local: VERSION, remote: m ? m[1] : "unknown",
            update_available: !!m && m[1] !== VERSION }); break; }
    case "update": case "self-update":
      console.log(execFileSync("git", ["-C", __dirname, "pull", "--ff-only"],
        { encoding: "utf8" })); break;
    case "install":
      console.log("irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex"); break;
    default: console.log("Unknown command:", cmd); console.log(HELP); process.exitCode = 2;
  }
}
main().catch(e => { console.error("Error:", e.message); process.exitCode = 1; });
