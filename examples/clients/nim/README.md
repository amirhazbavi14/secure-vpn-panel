# Nim client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent using only the Nim standard library
(`std/httpclient`, `std/json`).

## Prerequisites

- Nim 1.6 or 2.x (`nim --version`).
- A running agent (see `../../../docs/vps-connection.md`).
- For `https://` agent URLs, compile with `-d:ssl` and have OpenSSL
  installed; plain `http://127.0.0.1:8787` needs neither.

## Build and run

```sh
nim c -d:ssl -d:release status.nim
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
./status
```

Exit code is `0` only when `/api/status` returns HTTP 200, `2` when the
token is missing, and `1` on any other failure.

> Untested: no Nim compiler was available in the environment this
> example was written in.
