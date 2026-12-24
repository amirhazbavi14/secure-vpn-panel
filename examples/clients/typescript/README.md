# TypeScript API client example

`status.ts` is the typed version of the JavaScript example: it calls
`GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`), prints both JSON responses,
and exits `1` on any failure. Standard library only (global `fetch`),
no packages to install.

## Prerequisites

- [Bun](https://bun.sh), **or** Node.js 18+ with `ts-node`
  (plus `@types/node` so `process` type-checks)
- A running agent (see [`backend-node/`](../../../backend-node/) or
  [`backend/`](../../../backend/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> bun status.ts
# or, with ts-node:
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> npx ts-node status.ts
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.
