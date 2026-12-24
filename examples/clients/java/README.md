# Java API client example

`Status.java` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only
(`java.net.http`) — no build tool or dependencies, it runs as a
single-file source program.

## Prerequisites

- JDK 11 or newer
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> java Status.java
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.
