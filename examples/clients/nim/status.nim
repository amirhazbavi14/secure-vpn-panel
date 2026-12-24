## Secure VPN Panel - complete Nim client for the agent API.
## Standard library only (std/httpclient, std/json, std/uri).
## Subcommands: health, status, peers, logs,
## add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
## sub <token> [plain|clash|singbox], --help.
## Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
## (Bearer for /api/* except public health; never printed).
## Build & run: nim c -d:ssl -o:status status.nim && ./status health
## (-d:ssl enables HTTPS; without it only http:// URLs work.)
## Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import std/[httpclient, json, os, strutils, uri]

const Usage = """Usage: status <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"""

let base = getEnv("SVP_AGENT_URL", "http://127.0.0.1:8787")
  .strip(leading = false, trailing = true, chars = {'/'})
let token = getEnv("SVP_AGENT_TOKEN")

proc request(httpMethod: HttpMethod, path: string, auth: bool,
             payload: JsonNode = nil): int =
  if auth and token.len == 0:
    stderr.writeLine "error: SVP_AGENT_TOKEN is not set " &
      "(required for this command)"
    return 2
  var headers = newHttpHeaders({"Accept": "application/json"})
  if auth:
    headers["Authorization"] = "Bearer " & token
  var body = ""
  if payload != nil:
    headers["Content-Type"] = "application/json"
    body = $payload
  let client = newHttpClient(timeout = 15_000)
  defer: client.close()
  var resp: Response
  try:
    resp = client.request(base & path, httpMethod = httpMethod,
                          body = body, headers = headers)
  except CatchableError as e:
    stderr.writeLine "error: cannot reach agent at " & base & ": " & e.msg
    return 1
  var shown = resp.body.strip(leading = false, trailing = true,
                               chars = {'\n'})
  try:
    shown = parseJson(resp.body).pretty()
  except JsonParsingError:
    discard # keep raw body
  let code = int(resp.code)
  if code >= 200 and code < 300:
    if shown.len > 0: echo shown
    0
  else:
    stderr.writeLine "error: " & $httpMethod & " " &
      path.split('?')[0] & " -> HTTP " & $code
    if shown.len > 0: stderr.writeLine shown
    1

let args = commandLineParams()
if args.len == 0 or args[0] in ["-h", "--help", "help"]:
  echo Usage
  quit(if args.len == 0: 2 else: 0)
let cmd = args[0]
let rest = args[1 .. ^1]
var code = -1
case cmd
of "health":
  if rest.len == 0: code = request(HttpGet, "/api/health", auth = false)
of "status", "peers", "logs":
  if rest.len == 0: code = request(HttpGet, "/api/" & cmd, auth = true)
of "add-peer":
  if rest.len in [2, 3]:
    var payload = %*{"public_key": rest[0], "allowed_ips": rest[1]}
    if rest.len == 3: payload["name"] = %rest[2]
    code = request(HttpPost, "/api/peers", auth = true, payload = payload)
of "remove-peer":
  if rest.len == 1:
    code = request(HttpDelete,
      "/api/peers/" & encodeUrl(rest[0], usePlus = false), auth = true)
of "sub":
  if rest.len in [1, 2]:
    let fmt = if rest.len == 2: rest[1] else: "plain"
    if fmt notin ["plain", "clash", "singbox"]:
      stderr.writeLine "error: format must be plain, clash or singbox"
      quit(2)
    code = request(HttpGet,
      "/sub/" & encodeUrl(rest[0], usePlus = false) & "?format=" & fmt,
      auth = false)
else:
  discard
if code < 0:
  stderr.writeLine Usage
  quit(2)
quit(code)
