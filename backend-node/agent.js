#!/usr/bin/env node
"use strict";
/**
 * Secure VPN Panel — VPS backend agent (Node.js 18+, zero dependencies).
 *
 * Node.js edition of ../backend/agent.py — same API, same env vars.
 * Only node: builtins are used; there is nothing to `npm install`.
 *
 * Runs on YOUR VPS next to WireGuard and lets the panel talk to the server
 * over a token-authenticated HTTP JSON API.
 *
 * Security model (read docs/vps-connection.md):
 * - The API token comes from the SVP_AGENT_TOKEN environment variable.
 *   It is never hard-coded and never committed to git.
 * - Binds to 127.0.0.1 by default. Put it behind an HTTPS reverse proxy
 *   (Caddy/Nginx) before exposing it; never expose it plain to the internet.
 * - Every API request needs `Authorization: Bearer <token>` (or
 *   `X-SVP-Token`), compared in constant time. The only public routes are
 *   `/api/health` and `/sub/<token>`, where the unguessable subscription
 *   token in the path is itself the secret (also constant-time compared).
 * - Basic per-IP rate limiting and an append-only audit log.
 * - CORS is restricted to SVP_CORS_ORIGINS (comma-separated); default: none.
 *
 * Endpoints:
 *   GET    /api/health            -> {"ok": true, "version": ...}
 *   GET    /api/status            -> uptime, load, WireGuard peers, xray {installed, running}
 *   GET    /api/peers             -> list WireGuard peers + traffic counters
 *   POST   /api/peers             -> add peer {public_key, allowed_ips, name?}
 *   DELETE /api/peers/<pubkey>    -> remove peer (URL-encode the key)
 *   GET    /api/logs              -> recent audit-log entries (token required)
 *   GET    /sub/<token>           -> subscription body (public; token = secret)
 *                                    ?format=plain|clash|singbox (default plain)
 *   POST   /api/uuid              -> server-generated UUID {uuid}
 *   GET    /api/online-users      -> online users stored on this VPS
 *   POST   /api/online-users      -> create user; UUID generated on the VPS
 *   PUT/PATCH /api/online-users/<uuid> -> update (name/enabled/expiry/...)
 *   DELETE /api/online-users/<uuid>    -> delete online user
 *   GET    /api/online-users/<uuid>/config -> VLESS link + WG/Xray config
 *   GET    /api/online            -> live online status per user
 *   POST   /api/heartbeat         -> {uuid} (+ admin token, or sub_token)
 *
 * Online users persist in SVP_ONLINE_STORE (JSON, atomic writes; default
 * ./svp-online-store.json — set e.g. /var/lib/secure-vpn-panel/store.json
 * on a real VPS and keep it private). Config generation uses
 * SVP_PUBLIC_HOST, SVP_XRAY_PORT, SVP_XRAY_SNI, SVP_REALITY_PBK,
 * SVP_REALITY_SID, SVP_WG_PUBLIC_KEY, SVP_WG_PORT, SVP_DNS. /sub/<token>
 * also serves subscriptions from the online store.
 *
 * Subscriptions come from SVP_SUB_TOKENS_JSON (inline JSON) and/or the
 * SVP_SUB_FILE JSON file: an object mapping token -> {body, bodyClash?,
 * bodySingbox?, upload, download, total, expire, filename, title?}.
 * The map is re-read on every /sub fetch, so edits apply without a
 * restart. Never commit real subscription tokens; serve over HTTPS.
 *
 * WireGuard is driven through the `wg` CLI (execFile, no shell) when
 * available; when it is not (e.g. local testing), status/peers degrade
 * gracefully with "wireguard": {"available": false, ...} instead of
 * crashing. Adding/removing peers applies to the running interface
 * (`wg set`) and, when SVP_WG_CONF points at a writable wg0.conf,
 * persists there too.
 */
const http = require("node:http");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const crypto = require("node:crypto");
const { execFile } = require("node:child_process");

const VERSION = "2.3.0";
const TOKEN = process.env.SVP_AGENT_TOKEN || "";
const HOST = process.env.SVP_AGENT_HOST || "127.0.0.1";
const PORT = parseInt(process.env.SVP_AGENT_PORT || "8787", 10);
const WG_IFACE = process.env.SVP_WG_IFACE || "wg0";
const WG_CONF = process.env.SVP_WG_CONF || ""; // e.g. /etc/wireguard/wg0.conf
const AUDIT_LOG = process.env.SVP_AUDIT_LOG || ""; // e.g. /var/log/svp-agent.log
const CORS_ORIGINS = (process.env.SVP_CORS_ORIGINS || "")
  .split(",")
  .map((o) => o.trim())
  .filter(Boolean);
const RATE_LIMIT = parseInt(process.env.SVP_RATE_LIMIT || "60", 10); // requests / minute / IP
const SUB_TOKENS_JSON = process.env.SVP_SUB_TOKENS_JSON || ""; // inline token map JSON
const SUB_FILE = process.env.SVP_SUB_FILE || ""; // path to token map JSON file
const ONLINE_STORE = process.env.SVP_ONLINE_STORE || "svp-online-store.json";
const PUBLIC_HOST = process.env.SVP_PUBLIC_HOST || "vpn.example.com";
const XRAY_PORT = process.env.SVP_XRAY_PORT || "443";
const XRAY_SNI = process.env.SVP_XRAY_SNI || "www.speedtest.net";
const REALITY_PBK = process.env.SVP_REALITY_PBK || "";
const REALITY_SID = process.env.SVP_REALITY_SID || "";
const WG_PUBLIC_KEY = process.env.SVP_WG_PUBLIC_KEY || "";
const WG_PORT = process.env.SVP_WG_PORT || "51820";
const ONLINE_DNS = process.env.SVP_DNS || "1.1.1.1";
const XRAY_STATS_URL = process.env.SVP_XRAY_STATS_URL || ""; // optional JSON proxy
const STARTED = Date.now();
const MAX_BODY = 65536; // 64 KB JSON body cap

const hits = new Map(); // ip -> array of request timestamps (ms)
const recentAudit = []; // in-memory ring (max 200) for /api/logs
const KEY_RE = /^[A-Za-z0-9+/]{43}=$/;
const CIDR_RE = /^[0-9a-fA-F:./, ]+$/;

function audit(action, detail = "") {
  const ts = new Date().toISOString().replace(/\.\d{3}Z$/, "Z");
  const line = `${ts} ${action} ${detail}`.trim();
  recentAudit.push(line);
  if (recentAudit.length > 200) recentAudit.splice(0, recentAudit.length - 200);
  console.log(line);
  if (AUDIT_LOG) {
    try {
      fs.appendFileSync(AUDIT_LOG, line + "\n", "utf8");
    } catch {
      /* best effort, like the Python agent */
    }
  }
}

function run(cmd, timeoutMs = 10000) {
  return new Promise((resolve) => {
    execFile(cmd[0], cmd.slice(1), { timeout: timeoutMs }, (err, stdout, stderr) => {
      if (err && typeof err.code !== "number") {
        // spawn failure / timeout
        resolve({ rc: 1, out: "", err: String(err.message || err) });
        return;
      }
      resolve({
        rc: err ? err.code : 0,
        out: String(stdout || "").trim(),
        err: String(stderr || "").trim(),
      });
    });
  });
}

function executableInPath(name) {
  const dirs = (process.env.PATH || "").split(path.delimiter).filter(Boolean);
  for (const dir of dirs) {
    try {
      fs.accessSync(path.join(dir, name), fs.constants.X_OK);
      return true;
    } catch {
      /* keep looking */
    }
  }
  return false;
}

function wgAvailable() {
  return executableInPath("wg");
}

async function xrayStatus() {
  // {installed, running} for Xray-core; graceful when absent.
  // Running is `systemctl is-active xray` (short timeout); installed is
  // the binary on PATH / in the usual install locations, or implied by
  // a running service. No systemd / no xray -> both false, never throws.
  let running = false;
  if (executableInPath("systemctl")) {
    const { rc, out } = await run(["systemctl", "is-active", "xray"], 3000);
    running = rc === 0 && out === "active";
  }
  let installed = running || executableInPath("xray");
  if (!installed) {
    for (const p of ["/usr/local/bin/xray", "/usr/bin/xray"]) {
      try {
        fs.accessSync(p, fs.constants.X_OK);
        installed = true;
        break;
      } catch {
        /* keep looking */
      }
    }
  }
  return { installed, running };
}

async function wgPeers() {
  // Returns {available, peers}. Parses `wg show <iface> dump`.
  if (!wgAvailable()) return { available: false, peers: [] };
  const { rc, out } = await run(["wg", "show", WG_IFACE, "dump"]);
  if (rc !== 0 || !out) return { available: false, peers: [] };
  const peers = [];
  for (const line of out.split("\n").slice(1)) {
    // first line is the interface itself
    const f = line.split("\t");
    if (f.length < 8) continue;
    peers.push({
      public_key: f[0],
      endpoint: f[2] === "(none)" ? null : f[2],
      allowed_ips: f[3],
      latest_handshake: /^\d+$/.test(f[4]) ? parseInt(f[4], 10) : 0,
      transfer_rx_bytes: /^\d+$/.test(f[5]) ? parseInt(f[5], 10) : 0,
      transfer_tx_bytes: /^\d+$/.test(f[6]) ? parseInt(f[6], 10) : 0,
      persistent_keepalive: f[7],
    });
  }
  return { available: true, peers };
}

async function status() {
  const [{ available, peers }, xray] = await Promise.all([wgPeers(), xrayStatus()]);
  let load = null;
  try {
    load = os.loadavg();
  } catch {
    load = null;
  }
  return {
    ok: true,
    version: VERSION,
    uptime_seconds: Math.floor((Date.now() - STARTED) / 1000),
    load_average: load,
    wireguard: {
      available,
      interface: WG_IFACE,
      peer_count: peers.length,
      peers,
    },
    xray,
    online: await onlineSummary(),
  };
}

function persistPeer(publicKey, allowedIps, name, remove = false) {
  // Best-effort persistence into wg0.conf when SVP_WG_CONF is set.
  if (!WG_CONF) return "not-configured";
  try {
    let text = "";
    if (fs.existsSync(WG_CONF)) text = fs.readFileSync(WG_CONF, "utf8");
    const blocks = text.split(/\n(?=\[Peer\])/);
    const kept = blocks.filter((b) => !b.includes(`PublicKey = ${publicKey}`));
    text = kept.join("\n").replace(/\s+$/, "") + "\n";
    if (!remove) {
      const label = name ? `# ${name}\n` : "";
      text += `\n[Peer]\n${label}PublicKey = ${publicKey}\nAllowedIPs = ${allowedIps}\n`;
    }
    const tmp = WG_CONF + ".tmp";
    fs.writeFileSync(tmp, text, "utf8");
    fs.renameSync(tmp, WG_CONF);
    return "saved";
  } catch (exc) {
    return `error: ${exc.message || exc}`;
  }
}

function sendJson(req, res, code, obj) {
  const body = Buffer.from(JSON.stringify(obj), "utf8");
  const headers = {
    "Content-Type": "application/json",
    "Content-Length": body.length,
    Server: "SVPAgent/" + VERSION,
  };
  const origin = req.headers.origin || "";
  if (origin && CORS_ORIGINS.includes(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
    headers["Vary"] = "Origin";
  }
  res.writeHead(code, headers);
  res.end(body);
}

function clientIp(req) {
  return (req.socket && req.socket.remoteAddress) || "";
}

function rateLimited(req) {
  const now = Date.now();
  const ip = clientIp(req);
  let q = hits.get(ip);
  if (!q) {
    q = [];
    hits.set(ip, q);
  }
  while (q.length && q[0] < now - 60000) q.shift();
  q.push(now);
  return q.length > RATE_LIMIT;
}

function authorized(req) {
  if (!TOKEN) return false;
  let given = req.headers.authorization || "";
  if (given.startsWith("Bearer ")) given = given.slice(7);
  else given = req.headers["x-svp-token"] || "";
  // Hash both sides so timingSafeEqual always compares equal-length buffers.
  const a = crypto.createHash("sha256").update(String(given).trim()).digest();
  const b = crypto.createHash("sha256").update(TOKEN).digest();
  return crypto.timingSafeEqual(a, b);
}

function guard(req, res) {
  if (rateLimited(req)) {
    sendJson(req, res, 429, { ok: false, error: "rate limited" });
    return false;
  }
  if (!authorized(req)) {
    audit("auth-failed", clientIp(req));
    sendJson(req, res, 401, { ok: false, error: "unauthorized: bad or missing token" });
    return false;
  }
  return true;
}

/* ---------------- subscription endpoint (/sub/<token>) ---------------- */

const SUB_FORMATS = ["plain", "clash", "singbox"];

function loadSubTokens() {
  // Token map from SVP_SUB_FILE, overridden/extended by SVP_SUB_TOKENS_JSON.
  // Re-read per fetch so rotation needs no restart. A broken source is
  // audit-logged by source name only (never its contents) and treated as
  // empty, so a config typo yields 404s instead of a crash or a leak.
  const map = {};
  const merge = (raw, source) => {
    if (!raw) return;
    try {
      const parsed = JSON.parse(raw);
      if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
        throw new Error("not an object");
      }
      Object.assign(map, parsed);
    } catch {
      audit("sub-config-error", `source=${source}`);
    }
  };
  if (SUB_FILE) {
    try {
      merge(fs.readFileSync(SUB_FILE, "utf8"), "file");
    } catch {
      audit("sub-config-error", "source=file");
    }
  }
  merge(SUB_TOKENS_JSON, "env");
  return map;
}

function subInt(value) {
  const n = typeof value === "string" ? Number(value.trim()) : Number(value);
  return Number.isFinite(n) && n > 0 ? Math.floor(n) : 0;
}

function subPick(entry, keys) {
  for (const key of keys) {
    if (typeof entry[key] === "string" && entry[key] !== "") return entry[key];
  }
  return "";
}

function safeSubFilename(name, format) {
  const cleaned = String(name || "")
    .replace(/\\/g, "/")
    .split("/")
    .pop()
    .replace(/[^A-Za-z0-9._-]+/g, "-")
    .replace(/^[.-]+|[.-]+$/g, "")
    .slice(0, 100);
  if (cleaned) return cleaned;
  return format === "clash" ? "clash.yaml" : format === "singbox" ? "singbox.json" : "subscription.txt";
}

function safeSubTitle(entry, filename) {
  let title = subPick(entry, ["title", "profileTitle", "name"]).trim().slice(0, 100);
  if (!title) title = filename.replace(/\.[^.]*$/, "") || "Secure VPN Panel";
  // Header values must be ASCII; non-ASCII titles use the base64: form
  // subscription clients understand.
  return /^[\x20-\x7e]+$/.test(title) ? title : "base64:" + Buffer.from(title, "utf8").toString("base64");
}

function sendSubText(req, res, code, text, extraHeaders = {}) {
  const body = Buffer.from(text, "utf8");
  res.writeHead(code, {
    "Content-Type": "text/plain; charset=utf-8",
    "Content-Length": body.length,
    "Cache-Control": "no-store",
    "X-Content-Type-Options": "nosniff",
    Server: "SVPAgent/" + VERSION,
    ...extraHeaders,
  });
  res.end(req.method === "HEAD" ? undefined : body);
}

function handleSub(req, res, givenToken, formatRaw) {
  // Public route: the token in the path is the secret, so there is no
  // Bearer check — but rate limiting still applies, the compare is
  // constant-time over every known token, and the audit log records
  // only ok/fail + format, never the token (or the client IP).
  const format = String(formatRaw || "plain").toLowerCase();
  const logFormat = SUB_FORMATS.includes(format) ? format : "invalid";
  if (rateLimited(req)) {
    audit("sub-fetch", `fail format=${logFormat}`);
    sendSubText(req, res, 429, "rate limited\n");
    return;
  }
  const tokens = loadSubTokens();
  const givenHash = crypto.createHash("sha256").update(String(givenToken || "")).digest();
  let entry = null;
  for (const known of Object.keys(tokens)) {
    const knownHash = crypto.createHash("sha256").update(known).digest();
    if (crypto.timingSafeEqual(givenHash, knownHash)) entry = tokens[known]; // no early break
  }
  if (entry === null || entry === undefined) entry = onlineSubEntry(givenToken); // v2.3.0
  if (entry === null || entry === undefined) {
    audit("sub-fetch", `fail format=${logFormat}`);
    sendSubText(req, res, 404, "not found\n");
    return;
  }
  if (!SUB_FORMATS.includes(format)) {
    audit("sub-fetch", "fail format=invalid");
    sendSubText(req, res, 400, "format must be plain, clash or singbox\n");
    return;
  }
  if (typeof entry === "string") entry = { body: entry }; // shorthand
  if (entry === null || typeof entry !== "object" || Array.isArray(entry)) entry = {};
  const body =
    format === "clash"
      ? subPick(entry, ["bodyClash", "body_clash", "body"])
      : format === "singbox"
        ? subPick(entry, ["bodySingbox", "body_singbox", "body"])
        : subPick(entry, ["body"]);
  if (!body) {
    audit("sub-fetch", `fail format=${format}`);
    sendSubText(req, res, 404, "not found\n");
    return;
  }
  const filename = safeSubFilename(subPick(entry, ["filename"]), format);
  const userinfo =
    `upload=${subInt(entry.upload)}; download=${subInt(entry.download)}; ` +
    `total=${subInt(entry.total)}; expire=${subInt(entry.expire)}`;
  audit("sub-fetch", `ok format=${format}`);
  sendSubText(req, res, 200, body, {
    "subscription-userinfo": userinfo,
    "profile-title": safeSubTitle(entry, filename),
    "Content-Disposition": `attachment; filename="${filename}"`,
  });
}


/* -------- online users / UUID / config (v2.3.0) -------- */
// Users live ON the VPS in a JSON store: UUID + config are generated and
// served online by the server itself, not by the browser.
const UUID_RE = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;

function nowIso() { return new Date().toISOString().replace(/\.\d{3}Z$/, "Z"); }

function loadStore() {
  try {
    const data = JSON.parse(fs.readFileSync(ONLINE_STORE, "utf8"));
    if (data && typeof data === "object" && Array.isArray(data.users)) return data;
  } catch { /* missing/corrupt -> empty store */ }
  return { users: [] };
}

function saveStore(store) {
  fs.mkdirSync(path.dirname(path.resolve(ONLINE_STORE)), { recursive: true });
  const tmp = ONLINE_STORE + ".tmp";
  fs.writeFileSync(tmp, JSON.stringify(store, null, 2) + "\n", { encoding: "utf8", mode: 0o600 });
  fs.renameSync(tmp, ONLINE_STORE); // atomic on POSIX
}

function userExpired(u) {
  const exp = String(u.expires_at || "");
  return !!exp && exp.slice(0, 10) < new Date().toISOString().slice(0, 10);
}

function publicUser(u, includeSecret = false) {
  const out = {};
  for (const k of ["uuid","name","enabled","created_at","updated_at","expires_at",
                   "traffic_limit_gb","note","wg_address","wg_public_key",
                   "last_seen","last_heartbeat"]) out[k] = u[k] ?? null;
  out.expired = userExpired(u);
  out.subscription_path = "/sub/" + (u.sub_token || "");
  if (includeSecret) out.sub_token = u.sub_token || "";
  return out;
}

function nextWgAddress(users) {
  const used = new Set(users.map((u) => String(u.wg_address || "").split("/")[0]));
  for (let i = 2; i < 250; i++) if (!used.has(`10.8.0.${i}`)) return `10.8.0.${i}/32`;
  return "10.8.0.2/32";
}

function cleanUserFields(data, base = null) {
  const u = { ...(base || {}) };
  const str = (v) => (v === null || v === undefined ? "" : String(v));
  if ("name" in data || !base) u.name = str(data.name ?? "user").trim().slice(0, 80) || "user";
  if ("enabled" in data) u.enabled = !!data.enabled;
  else if (!base) u.enabled = true;
  for (const [key, limit] of [["expires_at",32],["note",200],["wg_public_key",64]]) {
    if (key in data) u[key] = str(data[key]).trim().slice(0, limit);
    else if (!base) u[key] = "";
  }
  if (u.wg_public_key && !KEY_RE.test(u.wg_public_key))
    throw new Error("wg_public_key must be a 44-char base64 WireGuard key");
  if ("traffic_limit_gb" in data || !base) {
    const n = Number(data.traffic_limit_gb || 0);
    if (!Number.isFinite(n)) throw new Error("traffic_limit_gb must be a number");
    u.traffic_limit_gb = Math.max(0, n);
  }
  return u;
}

function vlessLink(u) {
  const remark = encodeURIComponent(String(u.name || "Secure-VPN"));
  const pbk = REALITY_PBK || "REPLACE_WITH_REALITY_PUBLIC_KEY";
  const sid = REALITY_SID || "0123456789abcdef";
  return `vless://${u.uuid}@${PUBLIC_HOST}:${XRAY_PORT}?encryption=none&security=reality` +
    `&sni=${XRAY_SNI}&fp=chrome&pbk=${pbk}&sid=${sid}&type=tcp&flow=xtls-rprx-vision#${remark}`;
}

function configFor(u) {
  const port = /^\d+$/.test(XRAY_PORT) ? parseInt(XRAY_PORT, 10) : 443;
  const wgConf = "[Interface]\n" +
    "# PrivateKey stays on the client device — generate it there and\n" +
    "# send only the public key to the panel (wg_public_key).\n" +
    "PrivateKey = REPLACE_WITH_CLIENT_PRIVATE_KEY\n" +
    `Address = ${u.wg_address || "10.8.0.2/32"}\nDNS = ${ONLINE_DNS}\n\n[Peer]\n` +
    `PublicKey = ${WG_PUBLIC_KEY || "REPLACE_WITH_SERVER_PUBLIC_KEY"}\n` +
    `AllowedIPs = 0.0.0.0/0, ::/0\nEndpoint = ${PUBLIC_HOST}:${WG_PORT}\nPersistentKeepalive = 25\n`;
  const xrayClient = {
    log: { loglevel: "warning" },
    inbounds: [{ tag: "socks", port: 10808, protocol: "socks", settings: { udp: true } }],
    outbounds: [{ tag: "proxy", protocol: "vless",
      settings: { vnext: [{ address: PUBLIC_HOST, port,
        users: [{ id: u.uuid, encryption: "none", flow: "xtls-rprx-vision" }] }] },
      streamSettings: { network: "tcp", security: "reality",
        realitySettings: { serverName: XRAY_SNI, fingerprint: "chrome",
          publicKey: REALITY_PBK || "REPLACE_WITH_REALITY_PUBLIC_KEY",
          shortId: REALITY_SID || "0123456789abcdef" } } }],
  };
  return {
    ok: true, user: publicUser(u, true), uuid: u.uuid, vless_link: vlessLink(u),
    wireguard_config: wgConf, xray_client_config: JSON.stringify(xrayClient, null, 2),
    xray_server_client_entry: { id: u.uuid, email: String(u.name || u.uuid), flow: "xtls-rprx-vision" },
    subscription_path: "/sub/" + (u.sub_token || ""),
    host_configured: PUBLIC_HOST !== "vpn.example.com",
    reality_configured: !!REALITY_PBK,
    note: "Generated on the VPS. Set SVP_PUBLIC_HOST / SVP_REALITY_PBK / SVP_WG_PUBLIC_KEY " +
      "in the agent env for a ready-to-connect config; add xray_server_client_entry to your " +
      "Xray server inbound clients.",
  };
}

function onlineSubEntry(givenToken) {
  const givenHash = crypto.createHash("sha256").update(String(givenToken || "")).digest();
  let found = null;
  for (const u of loadStore().users) {
    const knownHash = crypto.createHash("sha256").update(String(u.sub_token || "")).digest();
    if (crypto.timingSafeEqual(givenHash, knownHash)) found = u; // no early break
  }
  if (!found || found.enabled === false || userExpired(found)) return null;
  const port = /^\d+$/.test(XRAY_PORT) ? parseInt(XRAY_PORT, 10) : 443;
  const clash = "proxies:\n  - name: \"" + String(found.name || "Secure-VPN").replace(/"/g, "'") +
    "\"\n    type: vless\n    server: " + PUBLIC_HOST + "\n    port: " + XRAY_PORT +
    "\n    uuid: " + found.uuid + "\n    network: tcp\n    tls: true\n    udp: true" +
    "\n    flow: xtls-rprx-vision\n    servername: " + XRAY_SNI +
    "\n    reality-opts:\n      public-key: " + (REALITY_PBK || "REPLACE_WITH_REALITY_PUBLIC_KEY") +
    "\n      short-id: " + (REALITY_SID || "0123456789abcdef") + "\n    client-fingerprint: chrome\n";
  const singbox = JSON.stringify({ outbounds: [{ type: "vless", tag: "proxy", server: PUBLIC_HOST,
    server_port: port, uuid: found.uuid, flow: "xtls-rprx-vision",
    tls: { enabled: true, server_name: XRAY_SNI,
      reality: { enabled: true, public_key: REALITY_PBK || "REPLACE_WITH_REALITY_PUBLIC_KEY",
        short_id: REALITY_SID || "0123456789abcdef" } } }] }, null, 2);
  let expire = 0;
  if (found.expires_at) {
    const t = Date.parse(String(found.expires_at).slice(0, 10) + "T00:00:00Z");
    if (Number.isFinite(t)) expire = Math.floor(t / 1000);
  }
  return { body: Buffer.from(vlessLink(found), "utf8").toString("base64"), bodyClash: clash,
    bodySingbox: singbox, title: String(found.name || "Secure VPN Panel"),
    filename: "subscription.txt",
    total: Math.floor(Number(found.traffic_limit_gb || 0) * 1024 ** 3), expire };
}

async function xrayOnlineIds() {
  // Xray's native stats API is gRPC; without a JSON proxy (SVP_XRAY_STATS_URL)
  // the honest answer is "unknown" and heartbeat/WireGuard decide instead.
  if (!XRAY_STATS_URL || typeof fetch !== "function") return null;
  try {
    const ctl = new AbortController();
    const timer = setTimeout(() => ctl.abort(), 3000);
    const resp = await fetch(XRAY_STATS_URL, { signal: ctl.signal });
    clearTimeout(timer);
    const data = await resp.json();
    const raw = Array.isArray(data) ? data : data.online || data.users || [];
    const ids = new Set();
    for (const item of raw || []) {
      if (typeof item === "string") ids.add(item);
      else if (item && typeof item === "object")
        for (const k of ["uuid","id","email","name"]) if (item[k]) ids.add(String(item[k]));
    }
    return ids;
  } catch { return null; }
}

async function onlineRows() {
  const users = loadStore().users;
  const { peers } = await wgPeers();
  const handshake = {};
  for (const peer of peers) handshake[peer.public_key] = peer.latest_handshake;
  const xrayIds = await xrayOnlineIds();
  const now = Math.floor(Date.now() / 1000);
  return users.map((u) => {
    const hb = u.last_heartbeat || 0;
    const wgHs = handshake[u.wg_public_key || ""] || 0;
    const last = Math.max(hb, wgHs);
    let state, source;
    if (u.enabled === false || userExpired(u)) { state = "disabled"; source = "store"; }
    else if (xrayIds && (xrayIds.has(u.uuid) || xrayIds.has(String(u.name)))) { state = "online"; source = "xray-stats"; }
    else if (last && now - last <= 180) { state = "online"; source = hb >= wgHs ? "heartbeat" : "wireguard-handshake"; }
    else if (last) { state = "offline"; source = "last-seen"; }
    else { state = "unknown"; source = "no-signal-yet"; }
    return { uuid: u.uuid, name: u.name, enabled: u.enabled !== false, expired: userExpired(u),
      status: state, source,
      last_seen: last ? new Date(last * 1000).toISOString().replace(/\.\d{3}Z$/, "Z") : null,
      wg_address: u.wg_address || null };
  });
}

async function onlineSummary() {
  try {
    const rows = await onlineRows();
    return { users: rows.length, online: rows.filter((r) => r.status === "online").length, store: ONLINE_STORE };
  } catch { return { users: 0, online: 0, store: ONLINE_STORE }; }
}

async function readJsonBody(req) {
  const raw = await readBody(req);
  const data = JSON.parse(raw.length ? raw.toString("utf8") : "{}");
  if (data === null || typeof data !== "object" || Array.isArray(data))
    throw new Error("JSON body must be an object");
  return data;
}

function readBody(req) {
  // Reads the request body, keeping at most MAX_BODY bytes (64 KB cap,
  // same truncation behaviour as the Python agent). Extra bytes are
  // drained and discarded so the connection stays usable.
  return new Promise((resolve, reject) => {
    const chunks = [];
    let kept = 0;
    req.on("data", (chunk) => {
      if (kept < MAX_BODY) {
        const take = chunk.subarray(0, MAX_BODY - kept);
        chunks.push(take);
        kept += take.length;
      }
    });
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", reject);
  });
}

function requestPath(req) {
  try {
    return new URL(req.url || "/", "http://localhost").pathname;
  } catch {
    return "/";
  }
}

async function handleGet(req, res) {
  const p = requestPath(req).replace(/\/+$/, "") || "/";
  if (p === "/sub" || p.startsWith("/sub/")) {
    // Subscription fetch: public, token in path (see handleSub).
    let url;
    try {
      url = new URL(req.url || "/", "http://localhost");
    } catch {
      url = new URL("http://localhost/");
    }
    const rawToken = p === "/sub" ? "" : p.slice("/sub/".length);
    let token = "";
    if (rawToken && !rawToken.includes("/")) {
      try {
        token = decodeURIComponent(rawToken);
      } catch {
        token = ""; // malformed escape -> unknown token -> 404
      }
    }
    handleSub(req, res, token, url.searchParams.get("format") || "plain");
    return;
  }
  if (p === "/" || p === "/api/health") {
    // Health is intentionally public and reveals nothing sensitive.
    sendJson(req, res, 200, { ok: true, service: "secure-vpn-panel-agent", version: VERSION });
    return;
  }
  if (!guard(req, res)) return;
  if (p === "/api/online-users") {
    const users = loadStore().users;
    sendJson(req, res, 200, { ok: true, count: users.length, users: users.map((u) => publicUser(u)) });
  } else if (p === "/api/online") {
    const rows = await onlineRows();
    sendJson(req, res, 200, { ok: true, count: rows.length,
      online: rows.filter((r) => r.status === "online").length, users: rows,
      xray_stats: XRAY_STATS_URL ? "configured" : "not-configured (heartbeat/WireGuard used)" });
  } else if (p.startsWith("/api/online-users/")) {
    const rest = p.slice("/api/online-users/".length);
    const isConfig = rest.endsWith("/config");
    let uid = "";
    try { uid = decodeURIComponent(isConfig ? rest.slice(0, -"/config".length) : rest).replace(/^\/+|\/+$/g, ""); } catch { uid = ""; }
    if (!UUID_RE.test(uid)) { sendJson(req, res, 400, { ok: false, error: "invalid uuid" }); return; }
    const u = loadStore().users.find((x) => x.uuid === uid);
    if (!u) { sendJson(req, res, 404, { ok: false, error: "online user not found" }); return; }
    if (isConfig) { audit("online-config", uid); sendJson(req, res, 200, configFor(u)); }
    else sendJson(req, res, 200, { ok: true, user: publicUser(u) });
  } else if (p === "/api/status") {
    sendJson(req, res, 200, await status());
  } else if (p === "/api/peers") {
    const { available, peers } = await wgPeers();
    sendJson(req, res, 200, { ok: true, wireguard_available: available, peers });
  } else if (p === "/api/logs") {
    let entries = recentAudit.slice();
    if (AUDIT_LOG && fs.existsSync(AUDIT_LOG)) {
      try {
        entries = fs.readFileSync(AUDIT_LOG, "utf8").split("\n").filter((l, i, a) => !(i === a.length - 1 && l === "")).slice(-200);
      } catch {
        /* fall back to the in-memory ring */
      }
    }
    sendJson(req, res, 200, { ok: true, count: entries.length, logs: entries });
  } else {
    sendJson(req, res, 404, { ok: false, error: "not found" });
  }
}

async function handleHeartbeat(req, res) {
  // Admin token, or the user's own subscription token as credential.
  if (rateLimited(req)) { sendJson(req, res, 429, { ok: false, error: "rate limited" }); return; }
  let data;
  try { data = await readJsonBody(req); }
  catch { sendJson(req, res, 400, { ok: false, error: "invalid JSON body" }); return; }
  const uid = String(data.uuid || "").trim();
  if (!UUID_RE.test(uid)) { sendJson(req, res, 400, { ok: false, error: "invalid uuid" }); return; }
  const store = loadStore();
  const u = store.users.find((x) => x.uuid === uid);
  if (!u) { sendJson(req, res, 404, { ok: false, error: "online user not found" }); return; }
  const subOk = !!data.sub_token && crypto.timingSafeEqual(
    crypto.createHash("sha256").update(String(data.sub_token)).digest(),
    crypto.createHash("sha256").update(String(u.sub_token || "")).digest());
  if (!authorized(req) && !subOk) {
    audit("auth-failed", clientIp(req));
    sendJson(req, res, 401, { ok: false, error: "unauthorized: bad or missing token" });
    return;
  }
  u.last_heartbeat = Math.floor(Date.now() / 1000);
  u.last_seen = nowIso();
  saveStore(store);
  audit("heartbeat", uid);
  sendJson(req, res, 200, { ok: true, uuid: uid, status: "online", last_seen: u.last_seen });
}

async function handleUpdate(req, res) {
  const p = requestPath(req).replace(/\/+$/, "");
  if (!guard(req, res)) return;
  const prefix = "/api/online-users/";
  if (!p.startsWith(prefix)) { req.resume(); sendJson(req, res, 404, { ok: false, error: "not found" }); return; }
  let uid = "";
  try { uid = decodeURIComponent(p.slice(prefix.length)).replace(/^\/+|\/+$/g, ""); } catch { uid = ""; }
  if (!UUID_RE.test(uid)) { sendJson(req, res, 400, { ok: false, error: "invalid uuid" }); return; }
  let data;
  try { data = await readJsonBody(req); }
  catch { sendJson(req, res, 400, { ok: false, error: "invalid JSON body" }); return; }
  const store = loadStore();
  const idx = store.users.findIndex((x) => x.uuid === uid);
  if (idx < 0) { sendJson(req, res, 404, { ok: false, error: "online user not found" }); return; }
  let updated;
  try { updated = cleanUserFields(data, store.users[idx]); }
  catch (exc) { sendJson(req, res, 400, { ok: false, error: exc.message }); return; }
  if (data.regenerate_sub_token) updated.sub_token = crypto.randomBytes(24).toString("base64url");
  updated.updated_at = nowIso();
  store.users[idx] = updated;
  saveStore(store);
  audit("online-user-update", uid);
  sendJson(req, res, 200, { ok: true, user: publicUser(updated, true) });
}

async function handlePost(req, res) {
  const p = requestPath(req).replace(/\/+$/, "");
  if (p === "/api/heartbeat") { await handleHeartbeat(req, res); return; }
  if (!guard(req, res)) return;
  if (p === "/api/uuid") {
    req.resume();
    const uid = crypto.randomUUID();
    audit("uuid-generated", uid);
    sendJson(req, res, 200, { ok: true, uuid: uid, generated_on: "vps" });
    return;
  }
  let data;
  try { data = await readJsonBody(req); }
  catch { sendJson(req, res, 400, { ok: false, error: "invalid JSON body" }); return; }
  if (p === "/api/online-users") {
    let fields;
    try { fields = cleanUserFields(data); }
    catch (exc) { sendJson(req, res, 400, { ok: false, error: exc.message }); return; }
    const store = loadStore();
    const u = { ...fields, uuid: crypto.randomUUID(),
      sub_token: crypto.randomBytes(24).toString("base64url"),
      wg_address: nextWgAddress(store.users),
      created_at: nowIso(), updated_at: nowIso(), last_seen: null, last_heartbeat: null };
    store.users.push(u);
    saveStore(store);
    audit("online-user-create", u.uuid);
    sendJson(req, res, 201, { ok: true, user: publicUser(u, true), config: configFor(u) });
    return;
  }
  if (p !== "/api/peers") {
    sendJson(req, res, 404, { ok: false, error: "not found" });
    return;
  }
  const str = (v) => (v === null || v === undefined ? "" : String(v));
  const pub = str(data.public_key).trim();
  const allowed = str(data.allowed_ips).trim();
  const name = str(data.name).trim().slice(0, 80);
  if (!KEY_RE.test(pub)) {
    sendJson(req, res, 400, { ok: false, error: "public_key must be a 44-char base64 WireGuard key" });
    return;
  }
  if (!allowed || !CIDR_RE.test(allowed)) {
    sendJson(req, res, 400, { ok: false, error: "allowed_ips must look like 10.8.0.2/32" });
    return;
  }
  let applied = "wireguard-unavailable";
  if (wgAvailable()) {
    const { rc, err } = await run(["wg", "set", WG_IFACE, "peer", pub, "allowed-ips", allowed]);
    applied = rc === 0 ? "live" : `error: ${err}`;
  }
  const persisted = persistPeer(pub, allowed, name);
  if (applied.startsWith("error") || String(persisted).startsWith("error")) {
    audit("peer-add-error", `${name || "-"} applied=${applied} persisted=${persisted}`);
  }
  audit("peer-add", `${name || "-"} ${allowed} applied=${applied} persisted=${persisted}`);
  sendJson(req, res, 200, { ok: true, applied, persisted, public_key: pub, allowed_ips: allowed });
}

async function handleDelete(req, res) {
  const p = requestPath(req);
  if (!guard(req, res)) return;
  if (p.startsWith("/api/online-users/")) {
    let uid = "";
    try { uid = decodeURIComponent(p.slice("/api/online-users/".length)).replace(/^\/+|\/+$/g, ""); } catch { uid = ""; }
    if (!UUID_RE.test(uid)) { sendJson(req, res, 400, { ok: false, error: "invalid uuid" }); return; }
    const store = loadStore();
    const before = store.users.length;
    store.users = store.users.filter((x) => x.uuid !== uid);
    if (store.users.length === before) { sendJson(req, res, 404, { ok: false, error: "online user not found" }); return; }
    saveStore(store);
    audit("online-user-delete", uid);
    sendJson(req, res, 200, { ok: true, deleted: uid });
    return;
  }
  const prefix = "/api/peers/";
  if (!p.startsWith(prefix)) {
    sendJson(req, res, 404, { ok: false, error: "not found" });
    return;
  }
  let pub;
  try {
    pub = decodeURIComponent(p.slice(prefix.length)).trim();
  } catch {
    sendJson(req, res, 400, { ok: false, error: "invalid public key" });
    return;
  }
  if (!KEY_RE.test(pub)) {
    sendJson(req, res, 400, { ok: false, error: "invalid public key" });
    return;
  }
  let applied = "wireguard-unavailable";
  if (wgAvailable()) {
    const { rc, err } = await run(["wg", "set", WG_IFACE, "peer", pub, "remove"]);
    applied = rc === 0 ? "live" : `error: ${err}`;
  }
  const persisted = persistPeer(pub, "", "", true);
  audit("peer-remove", `applied=${applied} persisted=${persisted}`);
  sendJson(req, res, 200, { ok: true, applied, persisted, public_key: pub });
}

function handleOptions(req, res) {
  const origin = req.headers.origin || "";
  const headers = { "Content-Length": "0", Server: "SVPAgent/" + VERSION };
  if (origin && CORS_ORIGINS.includes(origin)) {
    headers["Access-Control-Allow-Origin"] = origin;
    headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, PATCH, DELETE, OPTIONS";
    headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type, X-SVP-Token";
    headers["Vary"] = "Origin";
  }
  res.writeHead(204, headers);
  res.end();
}

async function handle(req, res) {
  // Per-request error guard: one bad request must never crash the agent.
  try {
    if (req.method === "OPTIONS") handleOptions(req, res);
    else if (req.method === "GET") await handleGet(req, res);
    else if (req.method === "POST") await handlePost(req, res);
    else if (req.method === "DELETE") await handleDelete(req, res);
    else if (req.method === "PUT" || req.method === "PATCH") await handleUpdate(req, res);
    else {
      req.resume();
      sendJson(req, res, 404, { ok: false, error: "not found" });
    }
  } catch (exc) {
    if (exc && (exc.code === "EPIPE" || exc.code === "ECONNRESET")) return;
    // Redact subscription tokens: /sub/<token> must never reach the log.
    const safeUrl = String(req.url || "")
      .replace(/\/sub\/[^/?\s]*/g, "/sub/[redacted]")
      .replace(/([?&]sub=)[^&\s]*/g, "$1[redacted]");
    audit("error", `${req.method} ${safeUrl}: ${exc && exc.name}: ${exc && exc.message}`);
    try {
      if (!res.headersSent) {
        sendJson(req, res, 500, { ok: false, error: "internal agent error (see /api/logs)" });
      } else {
        res.end();
      }
    } catch {
      /* client already gone */
    }
  }
}

function main() {
  if (!TOKEN) {
    console.error(
      "SVP_AGENT_TOKEN is not set. Generate one (e.g. `openssl rand -hex 32`) " +
        "and export it before starting the agent. Refusing to run without a token."
    );
    process.exit(1);
  }
  if (TOKEN.length < 24) {
    console.error("SVP_AGENT_TOKEN is too short (<24 chars). Use a long random token.");
    process.exit(1);
  }
  const server = http.createServer((req, res) => {
    handle(req, res);
  });
  server.on("error", (exc) => {
    console.error(`failed to start: ${exc.message}`);
    process.exit(1);
  });
  server.listen(PORT, HOST, () => {
    audit(
      "start",
      `listening on ${HOST}:${PORT} iface=${WG_IFACE} cors=${CORS_ORIGINS.length ? CORS_ORIGINS.join(",") : "none"}`
    );
  });
  const shutdown = () => server.close(() => process.exit(0));
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
}

if (require.main === module) main();

module.exports = { VERSION };
