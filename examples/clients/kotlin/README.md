# Kotlin API client example

`Status.kt` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only — it uses
`java.net.http` from the JDK, no dependencies.

## Prerequisites

- Kotlin/JVM (`kotlin` command) on JDK 11 or newer
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> kotlin Status.kt
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.
