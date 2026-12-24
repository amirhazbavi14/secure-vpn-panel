# Groovy client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent using `java.net.http.HttpClient` from a Groovy
script.

## Prerequisites

- JDK 11 or newer (for `java.net.http`).
- Groovy 3.x or 4.x (`groovy.json` ships with the standard distribution).
- A running agent (see `../../../docs/vps-connection.md`).

## Run

```sh
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
groovy Status.groovy
```

Exit code is `0` only when `/api/status` returns HTTP 200, `2` when the
token is missing, and `1` on any other failure.

> Untested: no Groovy/JDK was available in the environment this example
> was written in.
