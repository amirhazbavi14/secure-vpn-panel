# Clojure client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
Uses only JDK interop (`java.net.http`) — no Maven/Clojars dependencies, so no
`deps.edn` is needed.

## Prerequisites

- JDK 11+ (for `java.net.http`)
- Clojure CLI: https://clojure.org/guides/install_clojure
- A running agent (see `examples/install-agent.sh` in the project root)

## Run

```sh
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
clojure -M status.clj
echo "exit code: $?"
```

Use an `https://` URL when the agent is behind a TLS reverse proxy, so the
token is not sent in clear text.
