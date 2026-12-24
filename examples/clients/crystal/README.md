# Crystal client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent using only the Crystal standard library
(`HTTP::Client`, `JSON`). HTTPS works out of the box via OpenSSL.

## Prerequisites

- Crystal 1.x (`crystal --version`).
- A running agent (see `../../../docs/vps-connection.md`).

## Run

```sh
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
crystal run status.cr
```

Or build a native binary:

```sh
crystal build --release status.cr
./status
```

Exit code is `0` only when `/api/status` returns HTTP 200, `2` when the
token is missing, and `1` on any other failure.

> Untested: no Crystal compiler was available in the environment this
> example was written in.
