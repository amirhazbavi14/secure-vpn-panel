#!/usr/bin/env ruby
# frozen_string_literal: true

# Secure VPN Panel — Ruby API client example (health + status check).
# Standard library only (net/http).
#
# Usage:
#   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... ruby status.rb
#
# SVP_AGENT_URL defaults to http://127.0.0.1:8787. HTTPS URLs work too
# (put the agent behind an HTTPS reverse proxy for remote use).
# Exit code: 0 if both calls return HTTP 200, 1 otherwise.

require "net/http"
require "uri"

# One GET; prints "<label>: <code> <body>". Returns true on HTTP 200.
def check(label, url, token = nil)
  uri = URI.parse(url)
  req = Net::HTTP::Get.new(uri)
  req["Authorization"] = "Bearer #{token}" if token && !token.empty?

  res = Net::HTTP.start(uri.hostname, uri.port,
                        use_ssl: uri.scheme == "https",
                        open_timeout: 15, read_timeout: 15) do |http|
    http.request(req)
  end
  puts "#{label}: #{res.code} #{res.body.to_s.strip}"
  res.code.to_i == 200
rescue StandardError => e
  warn "#{label}: #{e.class}: #{e.message}"
  false
end

base = (ENV["SVP_AGENT_URL"] || "http://127.0.0.1:8787").sub(%r{/+\z}, "")
token = ENV["SVP_AGENT_TOKEN"]

ok = check("health", "#{base}/api/health") # public, no token
ok = check("status", "#{base}/api/status", token) && ok
exit(ok ? 0 : 1)
