# Bash client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API with `curl`, prints both responses, and exits non-zero if either
request fails or returns a non-2xx status (`set -euo pipefail` + `curl --fail`).

## Prerequisites

- Bash and `curl`
- A running agent (see `examples/install-agent.sh` in the project root)

## Run

```sh
chmod +x status.sh
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
./status.sh
echo "exit code: $?"
```

Handy in cron/systemd health checks: the exit code alone tells you whether the
agent is up and the token works. Use an `https://` URL when the agent is behind
a TLS reverse proxy, so the token is not sent in clear text.
