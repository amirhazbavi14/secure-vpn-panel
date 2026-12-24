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

Errors: `400` invalid key/CIDR/JSON · `401` bad or missing token ·
`404` unknown path · `429` rate limited (default 60/min/IP) ·
`500` internal agent error (details in `/api/logs`).

Example:

```bash
curl -H "Authorization: Bearer $SVP_AGENT_TOKEN" https://vpn.example.com/api/status
curl -X POST -H "Authorization: Bearer $SVP_AGENT_TOKEN" -H "Content-Type: application/json" \
  -d '{"public_key":"<44-char base64>","allowed_ips":"10.8.0.2/32","name":"phone"}' \
  https://vpn.example.com/api/peers
```

An OpenAPI/Swagger file is still on the [roadmap](../ROADMAP.md); this page
is the human-readable reference until then.
