# Secure VPN Panel — VPS backend agent

A tiny **Python 3 standard-library-only** agent (no `pip install` needed) that
runs on your VPS next to WireGuard and lets the Secure VPN Panel talk to your
server: live status, peer list with traffic counters, add/remove peers.

Full step-by-step guide: [`../docs/vps-connection.md`](../docs/vps-connection.md)

## Quick start (on the VPS)

```bash
# 1) Get the project
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel

# 2) Install the agent as a service (generates a random token, prints it once)
sudo bash examples/install-agent.sh

# 3) Put HTTPS in front of it (Caddy example in docs/vps-connection.md),
#    then open the panel -> VPS tab -> enter the agent URL + token -> Test.
```

Manual run (for testing):

```bash
export SVP_AGENT_TOKEN="$(openssl rand -hex 32)"
echo "$SVP_AGENT_TOKEN"          # copy it into the panel's VPS tab
python3 backend/agent.py         # listens on 127.0.0.1:8787
curl http://127.0.0.1:8787/api/health
curl -H "Authorization: Bearer $SVP_AGENT_TOKEN" http://127.0.0.1:8787/api/status
```

## 🟢 Online users / UUID / config (v2.5.0)

This agent stores users **on the VPS** (`SVP_ONLINE_STORE` JSON, atomic
writes): server-generated UUIDs, online VLESS/WireGuard/Xray configs,
subscription serving from the store, and live online status
(`/api/online-users`, `/api/online`, `/api/heartbeat`, `/api/uuid`).
Full guide: [`../docs/online-vps.md`](../docs/online-vps.md).

## Configuration (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `SVP_AGENT_TOKEN` | *(required)* | Long random API token. Never commit it. |
| `SVP_AGENT_HOST` | `127.0.0.1` | Bind address. Keep localhost; use a reverse proxy. |
| `SVP_AGENT_PORT` | `8787` | Listen port. |
| `SVP_WG_IFACE` | `wg0` | WireGuard interface name. |
| `SVP_WG_CONF` | *(empty)* | e.g. `/etc/wireguard/wg0.conf` — persist peer add/remove there. |
| `SVP_CORS_ORIGINS` | *(empty = none)* | Comma-separated panel origins allowed by CORS, e.g. `https://amirhazbavi14.github.io`. |
| `SVP_AUDIT_LOG` | *(stdout only)* | Append-only audit log file path. |
| `SVP_RATE_LIMIT` | `60` | Max requests per minute per IP. |
| `SVP_SUB_TOKENS_JSON` | *(empty)* | Inline subscription token map JSON (see below). |
| `SVP_ONLINE_STORE` | `./svp-online-store.json` | Online-users JSON store on the VPS (keep private). |
| `SVP_PUBLIC_HOST` | `vpn.example.com` | Public host/IP used in generated configs. |
| `SVP_XRAY_SNI` / `SVP_REALITY_PBK` / `SVP_REALITY_SID` | `www.speedtest.net` / — / — | REALITY settings for VLESS links. |
| `SVP_WG_PUBLIC_KEY` / `SVP_WG_PORT` / `SVP_DNS` | — / `51820` / `1.1.1.1` | WireGuard config generation. |
| `SVP_SUB_FILE` | *(empty)* | Path to a subscription token map JSON file. |

## API

All `/api/*` endpoints except `/api/health` need
`Authorization: Bearer <token>`. `/sub/<token>` is public — the
unguessable token in the path is the credential.

| Method | Path | Description |
|---|---|---|
| GET | `/api/health` | Liveness check (public, reveals nothing). |
| GET | `/sub/<token>` | Subscription body; `?format=plain\|clash\|singbox`. |
| GET | `/api/status` | Uptime, load average, WireGuard interface + peers. |
| GET | `/api/peers` | Peer list with handshake time and RX/TX byte counters. |
| POST | `/api/peers` | Add peer: `{"public_key": "...", "allowed_ips": "10.8.0.2/32", "name": "Ali"}`. |
| DELETE | `/api/peers/<url-encoded-public-key>` | Remove a peer. |

When WireGuard/`wg` is unavailable the agent still answers, with
`"wireguard_available": false` — it degrades instead of crashing.

## Subscription links (`/sub/<token>`)

Give each user a link like `https://your-domain/sub/<token>` that their
client (v2rayNG, Clash/Mihomo, sing-box, …) refreshes automatically.
The token map comes from `SVP_SUB_FILE` (a JSON file — preferred) and/or
`SVP_SUB_TOKENS_JSON` (inline JSON, overrides/extends the file). It is
re-read on every fetch, so adding/rotating a token needs no restart:

```json
{
  "REPLACE_WITH_A_LONG_RANDOM_TOKEN": {
    "body": "vless://…#My-VPN\n",
    "bodyClash": "proxies: […]\n",
    "bodySingbox": "{\"outbounds\": […]}\n",
    "upload": 0, "download": 0, "total": 10737418240, "expire": 1893456000,
    "filename": "my-vpn.txt", "title": "My VPN"
  }
}
```

```bash
openssl rand -hex 24   # generate a token like this, one per user
export SVP_SUB_FILE=/etc/svp-subs.json   # chmod 600, never commit it
curl https://your-domain/sub/<token>                 # plain body
curl "https://your-domain/sub/<token>?format=clash"  # bodyClash if set
curl "https://your-domain/sub/<token>?format=singbox"
```

`?format=clash|singbox` serves `bodyClash`/`bodySingbox` when present,
otherwise falls back to `body`. Responses are `text/plain` with
`subscription-userinfo` (upload/download/total bytes, `expire` as a Unix
timestamp; `0` = unlimited/never), `profile-title`, `Content-Disposition`
and `Cache-Control: no-store`. Unknown token → `404`. The token is
compared in constant time, fetches are rate-limited, and the audit log
records only `sub-fetch ok|fail format=…` — never the token. Treat a
subscription link like a password: HTTPS only, rotate the token if it
leaks (delete/replace its entry in the map).

## Security notes

- **Never expose the agent directly to the internet over plain HTTP.**
  Keep it on localhost and publish it through an HTTPS reverse proxy
  (Caddy/Nginx) — see `docs/vps-connection.md`.
- The token is compared in constant time; requests are rate-limited;
  peer add/remove and failed auth are written to the audit log.
- The agent can change your WireGuard peers — treat the token like a
  server password, rotate it if it leaks, and restrict CORS to your
  panel's origin only.

- `GET /api/logs` — recent audit-log entries (token required, last 200).
