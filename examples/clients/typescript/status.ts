/**
 * Secure VPN Panel — TypeScript API client example.
 * Calls GET /api/health (public) and GET /api/status (Bearer token),
 * prints both JSON responses, exits 1 on any failure. Stdlib only:
 * uses the global fetch (Node 18+ / Bun), no packages to install.
 *
 * Usage:
 *   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> bun status.ts
 *   # or: npx ts-node status.ts   (needs @types/node for `process`)
 */

interface HealthResponse {
  ok: boolean;
  service?: string;
  version?: string;
}

interface StatusResponse {
  ok: boolean;
  version?: string;
  uptime_seconds?: number;
  load_average?: number[] | null;
  wireguard?: {
    available: boolean;
    interface: string;
    peer_count: number;
    peers: unknown[];
  };
  error?: string;
}

const base: string = (process.env.SVP_AGENT_URL ?? "http://127.0.0.1:8787").replace(/\/+$/, "");
const token: string = process.env.SVP_AGENT_TOKEN ?? "";

async function get<T>(path: string, headers: Record<string, string> = {}): Promise<boolean> {
  const res: Response = await fetch(base + path, {
    headers: { Accept: "application/json", ...headers },
    signal: AbortSignal.timeout(15000),
  });
  const body = (await res.json().catch(() => null)) as T | null;
  console.log(`GET ${path} -> ${res.status}`);
  console.log(body === null ? "(non-JSON response)" : JSON.stringify(body, null, 2));
  return res.ok;
}

async function main(): Promise<void> {
  if (!token) console.error("warning: SVP_AGENT_TOKEN is not set; /api/status will fail");
  const healthOk = await get<HealthResponse>("/api/health");
  const statusOk = await get<StatusResponse>("/api/status", {
    Authorization: `Bearer ${token}`,
  });
  if (!healthOk || !statusOk) process.exit(1);
}

main().catch((err: unknown) => {
  console.error(`error: cannot reach agent at ${base}: ${err instanceof Error ? err.message : err}`);
  process.exit(1);
});
