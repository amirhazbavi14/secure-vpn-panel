## Secure VPN Panel - Nim API client example (status check).
## Uses only the standard library (std/httpclient, std/json).
## Usage:
##   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=<token> ./status

import std/[httpclient, json, os, strutils]

let base = getEnv("SVP_AGENT_URL", "http://127.0.0.1:8787")
  .strip(leading = false, trailing = true, chars = {'/'})
let token = getEnv("SVP_AGENT_TOKEN")

var client = newHttpClient(timeout = 15_000)
try:
  # Liveness check (public endpoint, no auth).
  let health = client.get(base & "/api/health")
  echo "health HTTP ", health.code, ": ", health.body

  if token.len == 0:
    stderr.writeLine "SVP_AGENT_TOKEN is not set; skipping /api/status."
    quit(2)

  client.headers = newHttpHeaders({"Authorization": "Bearer " & token})
  let status = client.get(base & "/api/status")
  echo "status HTTP ", status.code, ":"
  try:
    echo parseJson(status.body).pretty()
  except JsonParsingError:
    echo status.body # not JSON (e.g. a proxy error page)
  quit(if status.code == Http200: 0 else: 1)
except HttpRequestError as e:
  stderr.writeLine "unreachable: " & e.msg
  quit(1)
finally:
  client.close()
