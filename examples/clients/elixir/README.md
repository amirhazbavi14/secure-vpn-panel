# Elixir client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
Stdlib only (`:inets` / `:httpc`) — no Hex dependencies.

## Prerequisites

- Elixir (which includes Erlang/OTP): https://elixir-lang.org/install.html
- A running agent (see `examples/install-agent.sh` in the project root)

## Run

```sh
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
elixir status.exs
echo "exit code: $?"
```

Use an `https://` URL when the agent is behind a TLS reverse proxy, so the
token is not sent in clear text.
