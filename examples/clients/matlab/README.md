# MATLAB client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent using `webread` / `weboptions` (base MATLAB, no
toolboxes needed).

## Prerequisites

- MATLAB R2016b or newer (`webread`, `weboptions` HeaderFields and
  `jsonencode` are all in base MATLAB).
- A running agent (see `../../../docs/vps-connection.md`).

## Run

```sh
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
matlab -batch "status"
```

Or from the MATLAB command window, after `setenv` for the two variables:

```matlab
status
```

Expected output (values vary):

```
health: {"ok":true,"service":"secure-vpn-panel-agent","version":"1.1.1"}
status: {"version":"1.1.1","uptimeSec":12345,...}
```

A wrong token makes `webread` raise, and the error is printed to stderr.

> GNU Octave has `webread`, but its `weboptions` header support is
> incomplete, so the authenticated call may not work there. Untested:
> no MATLAB/Octave was available in the environment this example was
> written in.
