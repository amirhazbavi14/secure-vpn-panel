# 🔌 Agent API reference

The Python agent (`backend/agent.py`) and the Node.js agent
(`backend-node/agent.js`) expose the **same** token-authenticated HTTP JSON
API. The web panel's VPS tab and the C# CLI (`csharp/`) are clients of it.

Base URL: wherever you put the agent behind HTTPS, e.g.
`https://vpn.example.com` (agent itself binds `127.0.0.1:8787` by default).

Auth: every endpoint except health needs a header
`Authorization: Bearer <SVP_AGENT_TOKEN>` (or `X-SVP-Token: <token>`).
Never expose the agent plain-HTTP to the internet — see
[vps-connection.md](vps-connection.md).

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/health` | — | `{ok, service, version}` liveness check |
| GET | `/api/status` | ✅ | version, uptime, load average, WireGuard interface + peers |
| GET | `/api/peers` | ✅ | peers with endpoint, handshake, RX/TX counters |
| POST | `/api/peers` | ✅ | add peer `{public_key, allowed_ips, name?}` → `{applied, persisted}` |
| DELETE | `/api/peers/<url-encoded-public-key>` | ✅ | remove peer → `{applied, persisted}` |
| GET | `/api/logs` | ✅ | last 200 audit-log entries |
| GET | `/sub/<token>` | token in path | subscription (plain base64 / `?format=clash` / `?format=singbox`) |
| POST | `/api/uuid` | ✅ | generate a UUID **on the VPS** (v2.3.0) |
| GET | `/api/online-users` | ✅ | online users stored on the VPS |
| POST | `/api/online-users` | ✅ | create user — server-generated UUID → user + config |
| GET | `/api/online-users/<uuid>` | ✅ | one online user |
| PUT/PATCH | `/api/online-users/<uuid>` | ✅ | update (`enabled`, expiry, `regenerate_sub_token`, …) |
| DELETE | `/api/online-users/<uuid>` | ✅ | delete online user |
| GET | `/api/online-users/<uuid>/config` | ✅ | VLESS link + WireGuard/Xray config + subscription path |
| GET | `/api/online` | ✅ | live online status per user (Xray stats proxy / WG handshake / heartbeat / unknown) |
| POST | `/api/heartbeat` | ✅ or user `sub_token` | mark a user online |

Errors: `400` invalid key/CIDR/JSON · `401` bad or missing token ·
`404` unknown path · `429` rate limited (default 60/min/IP) ·
`500` internal agent error (details in `/api/logs`).

Example:

```bash
curl -H "Authorization: Bearer $SVP_AGENT_TOKEN" https://vpn.example.com/api/status
# v2.3.0 online user (UUID generated on the VPS) + its online config:
curl -X POST -H "Authorization: Bearer $SVP_AGENT_TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"phone","traffic_limit_gb":50}' https://vpn.example.com/api/online-users
curl -H "Authorization: Bearer $SVP_AGENT_TOKEN" https://vpn.example.com/api/online
curl -X POST -H "Authorization: Bearer $SVP_AGENT_TOKEN" -H "Content-Type: application/json" \
  -d '{"public_key":"<44-char base64>","allowed_ips":"10.8.0.2/32","name":"phone"}' \
  https://vpn.example.com/api/peers
```

An OpenAPI/Swagger file is still on the [roadmap](../ROADMAP.md); this page
is the human-readable reference until then.
