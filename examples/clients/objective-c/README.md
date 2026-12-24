# Objective-C — complete client

A complete command-line client for the secure-vpn-panel agent API
(not just a health check). Standard library only where the language
allows it; see Notes for the honest exceptions.

## Run

```bash
export SVP_AGENT_URL=http://127.0.0.1:8787   # or https://vpn.example.com
export SVP_AGENT_TOKEN=<agent token>          # never printed by the client
clang -framework Foundation status.m -o status   # macOS
./status health
```

## Subcommands

| Command | Request |
|---|---|
| `health` | `GET /api/health` (public, no token sent) |
| `status` | `GET /api/status` |
| `peers` | `GET /api/peers` |
| `logs` | `GET /api/logs` |
| `add-peer <pubkey> <allowed-ips> [name]` | `POST /api/peers` JSON `{public_key, allowed_ips, name?}` |
| `remove-peer <pubkey>` | `DELETE /api/peers/<url-encoded pubkey>` |
| `sub <token> [plain\|clash\|singbox]` | `GET /sub/<token>?format=...` (default `plain`) |
| `--help` | usage |

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.
`SVP_AGENT_TOKEN` is sent as `Authorization: Bearer ...` on `/api/*`
requests except public `health`; it is required for
`status`/`peers`/`logs`/`add-peer`/`remove-peer` and is never printed.
The subscription token is a path secret: it is URL-encoded and not echoed
in error messages.

Exit codes: `0` success (HTTP 2xx), `1` request/HTTP failure,
`2` usage error (unknown command, missing argument, bad format,
missing `SVP_AGENT_TOKEN`).

## Notes

Foundation only. Uses `NSURLConnection` synchronous API for macOS + GNUstep compatibility (deprecated on macOS but functional); HTTPS works. GNUstep build command is in the file header.
