# Erlang client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
Stdlib only (`inets` / `httpc`) — no external dependencies.

## Prerequisites

- Erlang/OTP (`erl` and `erlc`): https://www.erlang.org/downloads
- A running agent (see `examples/install-agent.sh` in the project root)

## Build and run

```sh
erlc status.erl
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
erl -noshell -s status main -s init stop
echo "exit code: $?"
```

The program calls `halt/1` itself, so the exit code reflects success/failure;
`-s init stop` is a fallback. Use an `https://` URL when the agent is behind a
TLS reverse proxy, so the token is not sent in clear text.
