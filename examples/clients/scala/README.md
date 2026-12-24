# Scala client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses. No library dependencies: it uses `java.net.http` from the JDK.
Works with Scala 2.13 and Scala 3.

## Prerequisites

- JDK 11+ (`java -version`) — required for `java.net.http`
- Scala 2.13+ or Scala 3, via [scala-cli](https://scala-cli.virtuslab.org/)
  or the classic `scala` runner

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
scala-cli run Status.scala
# or, with the classic runner:
scala Status.scala
```

Example output:

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`.
HTTPS base URLs work (put the agent behind an HTTPS reverse proxy for
remote use — see [docs/vps-connection.md](../../../docs/vps-connection.md)).
