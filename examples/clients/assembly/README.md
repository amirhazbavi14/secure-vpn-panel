# Assembly (x86-64 Linux) — raw-syscall client

A complete GET client for the agent API in hand-written x86-64
assembly: raw syscalls only, no libc. It parses `argv`/`envp`
directly from the initial stack, builds the HTTP request in a buffer,
and prints the raw response (status line, headers, body).

## Build & run

```bash
as status.s -o status.o && ld status.o -o status
./status health
SVP_AGENT_TOKEN=<agent token> ./status status
./status sub <subscription-token> clash
```

## Subcommands

| Command | Request |
|---|---|
| `health` | `GET /api/health` (public) |
| `status` | `GET /api/status` |
| `peers` | `GET /api/peers` |
| `logs` | `GET /api/logs` |
| `sub <token> [plain\|clash\|singbox]` | `GET /sub/<token>?format=...` (token URL-encoded) |
| `--help` | usage |

## Environment

- `SVP_AGENT_URL` — `http://<ipv4>[:port]`, default
  `http://127.0.0.1:8787`. Dotted-quad IPv4 only: raw syscalls have
  no DNS resolver and no TLS, so hostnames and `https://` are
  rejected with a clear error. No path prefix.
- `SVP_AGENT_TOKEN` — Bearer token for `status`/`peers`/`logs`;
  required for those, never printed.

Exit codes: `0` HTTP 2xx, `1` network/HTTP failure, `2` usage error.

## Notes

`add-peer`/`remove-peer` are intentionally not implemented here
(JSON body + `Content-Length` construction); every GET route of the
agent is covered, and the other 39 clients do the writes.
