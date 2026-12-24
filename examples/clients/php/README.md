# PHP API client example

`status.php` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only — a stream
context with `file_get_contents`, no extensions or Composer packages.

## Prerequisites

- PHP 7.4 or newer with `allow_url_fopen` enabled (the default)
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> php status.php
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.

> Full edition: the PHP panel lives in [`php/`](../../../php/).
