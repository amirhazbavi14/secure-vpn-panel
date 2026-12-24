#!/usr/bin/env julia
# Secure VPN Panel - complete Julia client for the agent API.
# Standard library only: Downloads (ships with Julia 1.6+), no packages.
# Subcommands: health, status, peers, logs,
# add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
# sub <token> [plain|clash|singbox], --help.
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Run: julia status.jl health
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.

using Downloads

const USAGE = """
Usage: julia status.jl <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"""

const BASE = rstrip(get(ENV, "SVP_AGENT_URL", "http://127.0.0.1:8787"), '/')
const TOKEN = get(ENV, "SVP_AGENT_TOKEN", "")

function url_encode(s::AbstractString)
    io = IOBuffer()
    for b in codeunits(s)
        c = Char(b)
        if isletter(c) && isascii(c) || isdigit(c) || c in "-_.~"
            write(io, b)
        else
            print(io, '%', uppercase(string(b, base=16, pad=2)))
        end
    end
    return String(take!(io))
end

function json_escape(s::AbstractString)
    replace(replace(replace(replace(replace(s,
        '\\' => "\\\\"), '"' => "\\\""),
        '\n' => "\\n"), '\r' => "\\r"), '\t' => "\\t")
end

function request(method, path, auth, payload=nothing)
    if auth && isempty(TOKEN)
        println(stderr,
            "error: SVP_AGENT_TOKEN is not set (required for this command)")
        return 2
    end
    headers = Pair{String,String}["Accept" => "application/json"]
    auth && push!(headers, "Authorization" => "Bearer $TOKEN")
    input = nothing
    if payload !== nothing
        push!(headers, "Content-Type" => "application/json")
        input = IOBuffer(payload)
    end
    io = IOBuffer()
    resp = Downloads.request(BASE * path; method=method, headers=headers,
                             input=input, output=io, timeout=15, throw=false)
    if resp isa Downloads.RequestError
        # With throw=false, non-2xx comes back as a Response (handled
        # below); RequestError means a transport failure.
        println(stderr, "error: cannot reach agent at $BASE: $(resp.message)")
        return 1
    end
    shown = rstrip(String(take!(io)), '\n')
    if 200 <= resp.status < 300
        isempty(shown) || println(shown)
        return 0
    end
    clean = split(path, '?')[1]
    println(stderr, "error: $method $clean -> HTTP $(resp.status)")
    isempty(shown) || println(stderr, shown)
    return 1
end

function main(args)
    if isempty(args) || args[1] in ("-h", "--help", "help")
        println(USAGE)
        return isempty(args) ? 2 : 0
    end
    cmd = args[1]
    rest = args[2:end]
    code = -1
    if cmd == "health" && isempty(rest)
        code = request("GET", "/api/health", false)
    elseif cmd in ("status", "peers", "logs") && isempty(rest)
        code = request("GET", "/api/$cmd", true)
    elseif cmd == "add-peer" && length(rest) in (2, 3)
        payload = "{\"public_key\":\"$(json_escape(rest[1]))\"," *
                  "\"allowed_ips\":\"$(json_escape(rest[2]))\""
        if length(rest) == 3
            payload *= ",\"name\":\"$(json_escape(rest[3]))\""
        end
        code = request("POST", "/api/peers", true, payload * "}")
    elseif cmd == "remove-peer" && length(rest) == 1
        code = request("DELETE", "/api/peers/$(url_encode(rest[1]))", true)
    elseif cmd == "sub" && length(rest) in (1, 2)
        fmt = length(rest) == 2 ? rest[2] : "plain"
        if !(fmt in ("plain", "clash", "singbox"))
            println(stderr, "error: format must be plain, clash or singbox")
            return 2
        end
        code = request("GET", "/sub/$(url_encode(rest[1]))?format=$fmt", false)
    end
    if code < 0
        println(stderr, USAGE)
        return 2
    end
    return code
end

exit(main(ARGS))
