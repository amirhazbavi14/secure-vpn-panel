# Python API client example

`status.py` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only
(`urllib`) — nothing to `pip install`.

## Prerequisites

- Python 3.8 or newer
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> python3 status.py
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.

> Full edition: the Python agent itself lives in
> [`backend/`](../../../backend/) (`backend/agent.py`).
