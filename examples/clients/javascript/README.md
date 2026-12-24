# JavaScript API client example

`status.js` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only — it uses
the global `fetch` built into Node 18+.

## Prerequisites

- Node.js 18 or newer (nothing to `npm install`)
- A running agent (see [`backend-node/`](../../../backend-node/) or
  [`backend/`](../../../backend/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> node status.js
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.

> Full edition: the Node.js agent itself lives in
> [`backend-node/`](../../../backend-node/), and the web panel (the full
> JavaScript client) is at the repository root.
