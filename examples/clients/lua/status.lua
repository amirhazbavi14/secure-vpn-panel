-- Secure VPN Panel - complete Lua client for the agent API.
--
-- Honest prerequisite: plain Lua has NO HTTP client in its standard
-- library. This client uses LuaSocket (socket.http + ltn12), which you
-- must install first, e.g.:
--   luarocks install luasocket        -- or your OS package: lua-socket
-- HTTPS URLs additionally need LuaSec (luarocks install luasec); when
-- it is present and SVP_AGENT_URL is https://, ssl.https is used
-- automatically. If LuaSocket is missing the script says so and
-- exits 1 - it does not silently shell out to curl.
--
-- Subcommands: health, status, peers, logs,
-- add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
-- sub <token> [plain|clash|singbox], --help.
-- Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
-- (Bearer for /api/* except public health; never printed).
-- Run: lua status.lua health
-- Exit: 0 ok, 1 request/HTTP failure, 2 usage error.

local USAGE = [[
Usage: lua status.lua <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN]]

local base = (os.getenv("SVP_AGENT_URL") or "http://127.0.0.1:8787")
  :gsub("/+$", "")
local token = os.getenv("SVP_AGENT_TOKEN") or ""

local ok_http, http = pcall(require, "socket.http")
local ok_ltn12, ltn12 = pcall(require, "ltn12")
if not (ok_http and ok_ltn12) then
  io.stderr:write("LuaSocket is required (plain Lua has no HTTP client):\n")
  io.stderr:write("  luarocks install luasocket\n")
  os.exit(1)
end
http.TIMEOUT = 15

local https = nil
if base:sub(1, 8) == "https://" then
  local ok_ssl, ssl_https = pcall(require, "ssl.https")
  if not ok_ssl then
    io.stderr:write("LuaSec is required for https:// URLs:\n")
    io.stderr:write("  luarocks install luasec\n")
    os.exit(1)
  end
  https = ssl_https
  https.TIMEOUT = 15
end

local function url_encode(s)
  return (s:gsub("[^A-Za-z0-9%-%_%.~]",
    function(c) return string.format("%%%02X", c:byte()) end))
end

local function json_escape(s)
  return (s:gsub('[\\"%c]', function(c)
    if c == '"' then return '\\"' end
    if c == '\\' then return '\\\\' end
    if c == '\n' then return '\\n' end
    if c == '\r' then return '\\r' end
    if c == '\t' then return '\\t' end
    return string.format('\\u%04x', c:byte())
  end))
end

local function request(method, path, auth, payload)
  if auth and token == "" then
    io.stderr:write(
      "error: SVP_AGENT_TOKEN is not set (required for this command)\n")
    return 2
  end
  local chunks = {}
  local headers = { ["Accept"] = "application/json" }
  if auth then headers["Authorization"] = "Bearer " .. token end
  local req = {
    url = base .. path,
    method = method,
    headers = headers,
    sink = ltn12.sink.table(chunks),
  }
  if payload then
    headers["Content-Type"] = "application/json"
    headers["Content-Length"] = tostring(#payload)
    req.source = ltn12.source.string(payload)
  end
  local transport = https or http
  local result, code = transport.request(req)
  if not result then
    io.stderr:write(string.format(
      "error: cannot reach agent at %s: %s\n", base, tostring(code)))
    return 1
  end
  local shown = table.concat(chunks):gsub("\n$", "")
  if type(code) == "number" and code >= 200 and code < 300 then
    if shown ~= "" then print(shown) end
    return 0
  end
  local clean = path:match("^[^?]*")
  io.stderr:write(string.format(
    "error: %s %s -> HTTP %s\n", method, clean, tostring(code)))
  if shown ~= "" then io.stderr:write(shown .. "\n") end
  return 1
end

local cmd = arg[1]
if not cmd or cmd == "-h" or cmd == "--help" or cmd == "help" then
  print(USAGE)
  os.exit(cmd and 0 or 2)
end

local code = -1
if cmd == "health" and #arg == 1 then
  code = request("GET", "/api/health", false)
elseif (cmd == "status" or cmd == "peers" or cmd == "logs") and #arg == 1 then
  code = request("GET", "/api/" .. cmd, true)
elseif cmd == "add-peer" and (#arg == 3 or #arg == 4) then
  local payload = string.format(
    '{"public_key":"%s","allowed_ips":"%s"',
    json_escape(arg[2]), json_escape(arg[3]))
  if #arg == 4 then
    payload = payload .. string.format(',"name":"%s"', json_escape(arg[4]))
  end
  payload = payload .. "}"
  code = request("POST", "/api/peers", true, payload)
elseif cmd == "remove-peer" and #arg == 2 then
  code = request("DELETE", "/api/peers/" .. url_encode(arg[2]), true)
elseif cmd == "sub" and (#arg == 2 or #arg == 3) then
  local fmt = arg[3] or "plain"
  if fmt ~= "plain" and fmt ~= "clash" and fmt ~= "singbox" then
    io.stderr:write("error: format must be plain, clash or singbox\n")
    os.exit(2)
  end
  code = request("GET",
    "/sub/" .. url_encode(arg[2]) .. "?format=" .. fmt, false)
end

if code < 0 then
  io.stderr:write(USAGE .. "\n")
  os.exit(2)
end
os.exit(code)
