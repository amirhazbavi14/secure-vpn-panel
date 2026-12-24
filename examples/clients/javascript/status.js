#!/usr/bin/env node
"use strict";
/** Secure VPN Panel - complete JavaScript (Node.js 18+) client.
 * Stdlib only: global fetch. Subcommands: health, status, peers, logs,
 * add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
 * sub <token> [plain|clash|singbox], --help.
 * Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
 * (Bearer for /api/* except public health; never printed).
 * Exit: 0 ok, 1 request/HTTP failure, 2 usage error. */
const base = (process.env.SVP_AGENT_URL || "http://127.0.0.1:8787").replace(/\/+$/, "");
const token = process.env.SVP_AGENT_TOKEN || "";
const USAGE = `Usage: node status.js <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN`;

async function request(method, path, { auth = true, payload } = {}) {
  if (auth && !token) {
    console.error("error: SVP_AGENT_TOKEN is not set (required for this command)");
    return 2;
  }
  const headers = { Accept: "application/json" };
  if (auth) headers.Authorization = `Bearer ${token}`;
  let body;
  if (payload !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(payload);
  }
  let res;
  try {
    res = await fetch(base + path, { method, headers, body, signal: AbortSignal.timeout(15000) });
  } catch (err) {
    console.error(`error: cannot reach agent at ${base}: ${err.message}`);
    return 1;
  }
  const text = await res.text();
  let shown = text.replace(/\n$/, "");
  try { shown = JSON.stringify(JSON.parse(text), null, 2); } catch { /* raw body */ }
  if (res.ok) { console.log(shown); return 0; }
  console.error(`error: ${method} ${path.split("?")[0]} -> HTTP ${res.status}`);
  if (shown) console.error(shown);
  return 1;
}

async function main(argv) {
  if (argv.length === 0 || ["-h", "--help", "help"].includes(argv[0])) {
    console.log(USAGE);
    return argv.length ? 0 : 2;
  }
  const [cmd, ...args] = argv;
  if (cmd === "health" && args.length === 0) return request("GET", "/api/health", { auth: false });
  if (["status", "peers", "logs"].includes(cmd) && args.length === 0)
    return request("GET", `/api/${cmd}`);
  if (cmd === "add-peer" && (args.length === 2 || args.length === 3)) {
    const payload = { public_key: args[0], allowed_ips: args[1] };
    if (args.length === 3) payload.name = args[2];
    return request("POST", "/api/peers", { payload });
  }
  if (cmd === "remove-peer" && args.length === 1)
    return request("DELETE", `/api/peers/${encodeURIComponent(args[0])}`);
  if (cmd === "sub" && (args.length === 1 || args.length === 2)) {
    const format = args[1] || "plain";
    if (!["plain", "clash", "singbox"].includes(format)) {
      console.error("error: format must be plain, clash or singbox");
      return 2;
    }
    return request("GET", `/sub/${encodeURIComponent(args[0])}?format=${format}`, { auth: false });
  }
  console.error(USAGE);
  return 2;
}

main(process.argv.slice(2)).then((code) => process.exit(code));
