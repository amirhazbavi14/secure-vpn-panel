-- Secure VPN Panel — Lua API client example (health + status check).
--
-- Honest prerequisite: plain Lua has NO HTTP client in its standard
-- library. This example uses LuaSocket (socket.http + ltn12), which you
-- must install first, e.g.:
--   luarocks install luasocket        -- or your OS package: lua-socket
-- HTTPS URLs additionally need LuaSec (luarocks install luasec) and a
-- switch from socket.http to ssl.https; plain HTTP to the local agent
-- (the default) needs only LuaSocket. If LuaSocket is missing the script
-- says so and exits 1 — it does not silently shell out to curl.
--
-- Usage:
--   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... lua status.lua
--
-- SVP_AGENT_URL defaults to http://127.0.0.1:8787.
-- Exit code: 0 if both calls return HTTP 200, 1 otherwise.

local ok_http, http = pcall(require, "socket.http")
local ok_ltn12, ltn12 = pcall(require, "ltn12")
if not (ok_http and ok_ltn12) then
  io.stderr:write("LuaSocket is required (plain Lua has no HTTP client):\n")
  io.stderr:write("  luarocks install luasocket\n")
  os.exit(1)
end
http.TIMEOUT = 15

-- One GET; prints "<label>: <code> <body>". Returns true on HTTP 200.
local function check(label, url, token)
  local chunks = {}
  local headers = {}
  if token and token ~= "" then
    headers["Authorization"] = "Bearer " .. token
  end
  local result, code = http.request({
    url = url,
    method = "GET",
    headers = headers,
    sink = ltn12.sink.table(chunks),
  })
  if not result then
    io.stderr:write(string.format("%s: %s\n", label, tostring(code)))
    return false
  end
  local body = table.concat(chunks):gsub("^%s+", ""):gsub("%s+$", "")
  print(string.format("%s: %s %s", label, tostring(code), body))
  return code == 200
end

local base = (os.getenv("SVP_AGENT_URL") or "http://127.0.0.1:8787"):gsub("/+$", "")
local token = os.getenv("SVP_AGENT_TOKEN")

local ok = check("health", base .. "/api/health") -- public, no token
ok = check("status", base .. "/api/status", token) and ok
os.exit(ok and 0 or 1)
