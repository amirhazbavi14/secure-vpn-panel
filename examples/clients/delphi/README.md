# Delphi / Free Pascal client example

Calls `GET /api/health` and the authenticated `GET /api/status` on the
secure-vpn-panel agent. One console source (`Status.dpr`), two
compilers, selected with `{$IFDEF FPC}`:

- **Free Pascal:** `fphttpclient` (`TFPHTTPClient`) from fcl-web.
- **Delphi:** `System.Net.HttpClient` (`THTTPClient`) from the RTL.

## Prerequisites

- Free Pascal 3.2+ with fcl-web, **or** Delphi 10.4+ (any edition with
  the RTL HTTP client).
- A running agent (see `../../../docs/vps-connection.md`).
- HTTPS: FPC needs the OpenSSL libraries installed at runtime
  (`libssl`); Delphi uses the OS TLS stack.

## Build and run

Free Pascal:

```sh
fpc -O2 Status.dpr
export SVP_AGENT_URL=https://vpn.example.com   # default http://127.0.0.1:8787
export SVP_AGENT_TOKEN=<your agent token>
./Status
```

Delphi: open `Status.dpr` in the IDE (or `dcc64 Status.dpr` from a
RAD Studio command prompt), set the same environment variables, and
run `Status.exe`.

Exit code is `0` only when `/api/status` returns HTTP 200, `2` when the
token is missing, and `1` on any other failure.

> Untested: neither Free Pascal nor Delphi was available in the
> environment this example was written in.
