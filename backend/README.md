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

## API

All endpoints except `/api/health` need `Authorization: Bearer <token>`.

| Method | Path | Description |
|---|---|---|
| GET | `/api/health` | Liveness check (public, reveals nothing). |
| GET | `/api/status` | Uptime, load average, WireGuard interface + peers. |
| GET | `/api/peers` | Peer list with handshake time and RX/TX byte counters. |
| POST | `/api/peers` | Add peer: `{"public_key": "...", "allowed_ips": "10.8.0.2/32", "name": "Ali"}`. |
| DELETE | `/api/peers/<url-encoded-public-key>` | Remove a peer. |

When WireGuard/`wg` is unavailable the agent still answers, with
`"wireguard_available": false` — it degrades instead of crashing.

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
