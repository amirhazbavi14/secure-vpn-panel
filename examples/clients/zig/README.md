# Zig client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent using `std.http.Client` from the standard
library (TLS included, no external packages).

## Prerequisites

- Zig 0.13.x or 0.14.x. The `std.http.Client.fetch` API used here
  changed in later Zig releases, so newer versions may need small
  adjustments.
- A running agent (see `../../../docs/vps-connection.md`).

## Build and run

```sh
zig build-exe -O ReleaseSafe status.zig
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
./status
```

Or run without a separate build step: `zig run status.zig`.

Exit code is `0` only when `/api/status` returns HTTP 200, `2` when the
token is missing, and `1` on any other failure.

> Untested: no Zig compiler was available in the environment this
> example was written in.
