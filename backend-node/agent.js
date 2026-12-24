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

const VERSION = "2.2.0";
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
  if (p === "/api/status") {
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

async function handlePost(req, res) {
  const p = requestPath(req).replace(/\/+$/, "");
  if (!guard(req, res)) return;
  if (p !== "/api/peers") {
    req.resume();
    sendJson(req, res, 404, { ok: false, error: "not found" });
    return;
  }
  let data;
  try {
    const raw = await readBody(req);
    data = JSON.parse(raw.length ? raw.toString("utf8") : "{}");
    if (data === null || typeof data !== "object" || Array.isArray(data)) {
      throw new Error("JSON body must be an object");
    }
  } catch {
    sendJson(req, res, 400, { ok: false, error: "invalid JSON body" });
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
    headers["Access-Control-Allow-Methods"] = "GET, POST, DELETE, OPTIONS";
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
