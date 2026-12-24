#!/usr/bin/env node
"use strict";
/**
 * Secure VPN Panel — JavaScript (Node.js 18+) API client example.
 * Calls GET /api/health (public) and GET /api/status (Bearer token),
 * prints both JSON responses, exits 1 on any failure. Stdlib only:
 * uses the global fetch built into Node 18+, nothing to install.
 *
 * Usage:
 *   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> node status.js
 */
const base = (process.env.SVP_AGENT_URL || "http://127.0.0.1:8787").replace(/\/+$/, "");
const token = process.env.SVP_AGENT_TOKEN || "";

async function get(path, headers = {}) {
  const res = await fetch(base + path, {
    headers: { Accept: "application/json", ...headers },
    signal: AbortSignal.timeout(15000),
  });
  const text = await res.text();
  let body;
  try {
    body = JSON.parse(text);
  } catch {
    body = text;
  }
  console.log(`GET ${path} -> ${res.status}`);
  console.log(typeof body === "string" ? body : JSON.stringify(body, null, 2));
  return res.ok;
}

async function main() {
  if (!token) console.error("warning: SVP_AGENT_TOKEN is not set; /api/status will fail");
  const healthOk = await get("/api/health");
  const statusOk = await get("/api/status", { Authorization: `Bearer ${token}` });
  if (!healthOk || !statusOk) process.exit(1);
}

main().catch((err) => {
  console.error(`error: cannot reach agent at ${base}: ${err.message}`);
  process.exit(1);
});
