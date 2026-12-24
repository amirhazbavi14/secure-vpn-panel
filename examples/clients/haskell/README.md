# Haskell client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses.

## Prerequisites

Haskell's standard library (`base`) has **no HTTP client**, and the
usual libraries (`http-client`, `Network.HTTP`) are Hackage packages,
not stdlib. So this example uses only GHC boot libraries (`base` +
`process`) and shells out to curl:

- GHC / runghc (`ghc --version`) — no Hackage packages needed
- `curl` on `PATH` (`curl --version`)

The token is fed to curl through its stdin config (`curl -K -`), not as
a command-line argument, so it does not appear in the process list.
HTTPS base URLs work because curl handles TLS.

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
runghc Status.hs
# or compile it: ghc -O Status.hs -o status && ./status
```

Example output:

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`
(including when curl is not installed, which is reported explicitly).
