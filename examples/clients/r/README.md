# R client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses.

## Prerequisites

- R 4.0+ (`Rscript --version`) — the script runs on **base R alone**,
  using a `url()` connection with a `headers` argument; no packages
  needed for plain HTTP to the local agent.
- Optional but recommended: the
  [curl](https://cran.r-project.org/package=curl) package
  (`install.packages("curl")`). Base R does not expose the HTTP status
  code and reports a non-2xx response as a connection error, so without
  the package "success" means the request worked and a body came back
  (printed as `health: OK {...}`). If the curl package is installed the
  script uses it automatically, prints the real status code, and HTTPS
  works reliably.

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
Rscript status.R
```

Example output (with the curl package; base R prints `OK` instead of
the code):

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls succeed (HTTP 200 with the curl
package), otherwise `1`.
