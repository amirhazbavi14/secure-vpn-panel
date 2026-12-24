# Go client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses. Standard library only — no modules to download. Adapted from
[`../status.go`](../status.go), with the health call added.

## Prerequisites

- Go 1.16+ (`go version`)

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
go run status.go
# or build it: go build -o status status.go && ./status
```

Example output:

```
health: 200 OK {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 OK {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`.
HTTPS base URLs work (put the agent behind an HTTPS reverse proxy for
remote use — see [docs/vps-connection.md](../../../docs/vps-connection.md)).
