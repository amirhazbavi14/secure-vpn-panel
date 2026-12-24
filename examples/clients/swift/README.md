# Swift API client example

`status.swift` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only —
Foundation `URLSession` (with a semaphore to make it synchronous), no
packages. Works on macOS and Linux.

## Prerequisites

- Swift 5.5 or newer
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> swift status.swift
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.
