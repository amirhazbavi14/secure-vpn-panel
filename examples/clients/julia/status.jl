#!/usr/bin/env julia
# Secure VPN Panel — Julia API client example (health + status check).
# Standard library only: Downloads (ships with Julia 1.6+), no packages.
#
# Usage:
#   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... julia status.jl
#
# SVP_AGENT_URL defaults to http://127.0.0.1:8787. HTTPS URLs work too
# (put the agent behind an HTTPS reverse proxy for remote use).
# Exit code: 0 if both calls return HTTP 200, 1 otherwise.

using Downloads

# One GET; prints "<label>: <code> <body>". Returns true on HTTP 200.
function check(label, url, token=nothing)
    headers = Pair{String,String}[]
    if token !== nothing && !isempty(token)
        push!(headers, "Authorization" => "Bearer $token")
    end
    io = IOBuffer()
    # throw=false: a non-2xx or network failure comes back as a
    # Downloads.RequestError instead of raising, so we can report it.
    resp = Downloads.request(url; method="GET", headers=headers,
                             output=io, timeout=15, throw=false)
    if resp isa Downloads.RequestError
        println(stderr, "$label: $(resp.message)")
        return false
    end
    body = strip(String(take!(io)))
    println("$label: $(resp.status) $body")
    return resp.status == 200
end

base = rstrip(get(ENV, "SVP_AGENT_URL", "http://127.0.0.1:8787"), '/')
token = get(ENV, "SVP_AGENT_TOKEN", nothing)

ok = check("health", "$base/api/health") # public, no token
ok = check("status", "$base/api/status", token) && ok
exit(ok ? 0 : 1)
