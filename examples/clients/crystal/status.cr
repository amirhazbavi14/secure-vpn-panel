# Secure VPN Panel - Crystal API client example (status check).
# Uses only the standard library (HTTP::Client, JSON).
# Usage:
#   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=<token> crystal run status.cr

require "http/client"
require "json"
require "uri"

base = (ENV["SVP_AGENT_URL"]? || "http://127.0.0.1:8787").rstrip('/')
token = ENV["SVP_AGENT_TOKEN"]? || ""

begin
  uri = URI.parse(base)
  client = HTTP::Client.new(uri)
  client.connect_timeout = 15.seconds
  client.read_timeout = 15.seconds

  # Liveness check (public endpoint, no auth).
  health = client.get("/api/health")
  puts "health HTTP #{health.status_code}: #{health.body}"

  if token.empty?
    STDERR.puts "SVP_AGENT_TOKEN is not set; skipping /api/status."
    exit 2
  end

  headers = HTTP::Headers{"Authorization" => "Bearer #{token}"}
  status = client.get("/api/status", headers: headers)
  puts "status HTTP #{status.status_code}:"
  begin
    puts JSON.parse(status.body).to_pretty_json
  rescue JSON::ParseException
    puts status.body # not JSON (e.g. a proxy error page)
  end
  exit(status.status_code == 200 ? 0 : 1)
rescue ex : IO::Error
  STDERR.puts "unreachable: #{ex.message}"
  exit 1
end
