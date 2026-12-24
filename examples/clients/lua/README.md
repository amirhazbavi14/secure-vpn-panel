# Lua client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses.

## Prerequisites

Plain Lua has **no HTTP client in its standard library**, so this
example needs [LuaSocket](https://lunarmodules.github.io/luasocket/)
(`socket.http` + `ltn12`) — this is the one non-stdlib dependency:

- Lua 5.1+ (`lua -v`)
- LuaSocket: `luarocks install luasocket` (or your OS package, e.g.
  `lua-socket` on Debian/Ubuntu)

If LuaSocket is missing, the script prints the install command and
exits `1`; it does not silently shell out to curl. HTTPS base URLs
additionally need [LuaSec](https://github.com/lunarmodules/luasec)
(`luarocks install luasec`) and switching `socket.http` to `ssl.https`
in the script — plain HTTP to the local agent needs only LuaSocket.

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
lua status.lua
```

Example output:

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`.
