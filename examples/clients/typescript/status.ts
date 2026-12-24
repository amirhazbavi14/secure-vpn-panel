#!/usr/bin/env -S deno run --allow-env --allow-net
/**
 * Secure VPN Panel - complete TypeScript client.
 * Runs as-is under Deno (above) or Bun (`bun status.ts health`), and
 * compiles with tsc for Node 18+ (`npx tsc status.ts --module nodenext
 * --target es2022 --moduleResolution nodenext`, then `node status.js`).
 * No dependencies: uses the standard fetch available in all three.
 * Subcommands: health, status, peers, logs,
 * add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
 * sub <token> [plain|clash|singbox], --help.
 * Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
 * (Bearer for /api/* except public health; never printed).
 * Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
 */
// Minimal ambient declarations so this file type-checks without
// @types/node or Deno types installed.
declare const process: { env: Record<string, string | undefined>; argv: string[]; exit(code: number): never } | undefined;
declare const Deno: { env: { get(k: string): string | undefined }; args: string[]; exit(code: number): never } | undefined;

type Command = "health" | "status" | "peers" | "logs" | "add-peer" | "remove-peer" | "sub";
type SubFormat = "plain" | "clash" | "singbox";

const env = (name: string): string =>
  (typeof Deno !== "undefined" ? Deno.env.get(name) : process?.env[name]) ?? "";
const base: string = (env("SVP_AGENT_URL") || "http://127.0.0.1:8787").replace(/\/+$/, "");
const token: string = env("SVP_AGENT_TOKEN");

const USAGE = `Usage: status.ts <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN`;

interface RequestOptions { auth?: boolean; payload?: Record<string, string>; }

async function request(method: string, path: string, opts: RequestOptions = {}): Promise<number> {
  const auth = opts.auth ?? true;
  if (auth && !token) {
    console.error("error: SVP_AGENT_TOKEN is not set (required for this command)");
    return 2;
  }
  const headers: Record<string, string> = { Accept: "application/json" };
  if (auth) headers.Authorization = `Bearer ${token}`;
  let body: string | undefined;
  if (opts.payload !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(opts.payload);
  }
  let res: Response;
  try {
    res = await fetch(base + path, { method, headers, body, signal: AbortSignal.timeout(15000) });
  } catch (err) {
    console.error(`error: cannot reach agent at ${base}: ${(err as Error).message}`);
    return 1;
  }
  const text: string = await res.text();
  let shown: string = text.replace(/\n$/, "");
  try { shown = JSON.stringify(JSON.parse(text) as unknown, null, 2); } catch { /* raw */ }
  if (res.ok) { console.log(shown); return 0; }
  console.error(`error: ${method} ${path.split("?")[0]} -> HTTP ${res.status}`);
  if (shown) console.error(shown);
  return 1;
}

async function main(argv: string[]): Promise<number> {
  if (argv.length === 0 || ["-h", "--help", "help"].includes(argv[0])) {
    console.log(USAGE);
    return argv.length ? 0 : 2;
  }
  const cmd = argv[0] as Command;
  const args: string[] = argv.slice(1);
  switch (cmd) {
    case "health":
      if (args.length === 0) return request("GET", "/api/health", { auth: false });
      break;
    case "status": case "peers": case "logs":
      if (args.length === 0) return request("GET", `/api/${cmd}`);
      break;
    case "add-peer":
      if (args.length === 2 || args.length === 3) {
        const payload: Record<string, string> = { public_key: args[0], allowed_ips: args[1] };
        if (args.length === 3) payload.name = args[2];
        return request("POST", "/api/peers", { payload });
      }
      break;
    case "remove-peer":
      if (args.length === 1) return request("DELETE", `/api/peers/${encodeURIComponent(args[0])}`);
      break;
    case "sub":
      if (args.length === 1 || args.length === 2) {
        const format = (args[1] || "plain") as SubFormat;
        if (!["plain", "clash", "singbox"].includes(format)) {
          console.error("error: format must be plain, clash or singbox");
          return 2;
        }
        return request("GET", `/sub/${encodeURIComponent(args[0])}?format=${format}`, { auth: false });
      }
      break;
  }
  console.error(USAGE);
  return 2;
}

const argv: string[] = typeof Deno !== "undefined" ? Deno.args : (process?.argv.slice(2) ?? []);
main(argv).then((code: number) => {
  if (typeof Deno !== "undefined") Deno.exit(code); else process?.exit(code);
});
