# Rust client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses. Standard library only — the HTTP request is written by hand
over `std::net::TcpStream`, no crates. Host, port and an optional path
prefix are parsed from `SVP_AGENT_URL`. Adapted from
[`../status.rs`](../status.rs), which hard-coded `127.0.0.1:8787` and
only checked status.

## Prerequisites

- Rust (`rustc --version`); no Cargo project needed

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
rustc -O status.rs -o status
./status
```

Example output:

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`.

**Plain HTTP only:** std has no TLS, so an `https://` base URL is
rejected with an error. That is fine for the local agent; for a remote
agent behind an HTTPS reverse proxy, use a real HTTP crate such as
[reqwest](https://docs.rs/reqwest) instead.
