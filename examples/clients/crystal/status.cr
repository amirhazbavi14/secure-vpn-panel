# Secure VPN Panel - complete Crystal client for the agent API.
# Standard library only (HTTP::Client, JSON, URI).
# Subcommands: health, status, peers, logs,
# add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
# sub <token> [plain|clash|singbox], --help.
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Run: crystal run status.cr -- health
#   or crystal build status.cr -o status && ./status health
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
require "http/client"
require "json"
require "uri"

USAGE = <<-TEXT
Usage: status <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
TEXT

BASE  = (ENV["SVP_AGENT_URL"]? || "http://127.0.0.1:8787").rstrip('/')
TOKEN = ENV["SVP_AGENT_TOKEN"]? || ""

def request(method : String, path : String, auth : Bool,
            payload : Hash(String, String)? = nil) : Int32
  if auth && TOKEN.empty?
    STDERR.puts "error: SVP_AGENT_TOKEN is not set (required for this command)"
    return 2
  end
  headers = HTTP::Headers{"Accept" => "application/json"}
  headers["Authorization"] = "Bearer #{TOKEN}" if auth
  body = nil
  if payload
    headers["Content-Type"] = "application/json"
    body = payload.to_json
  end
  begin
    resp = HTTP::Client.exec(method, BASE + path, headers: headers, body: body)
  rescue ex : IO::Error | Socket::Error
    STDERR.puts "error: cannot reach agent at #{BASE}: #{ex.message}"
    return 1
  end
  shown = resp.body.rstrip('\n')
  begin
    shown = JSON.parse(resp.body).to_pretty_json
  rescue JSON::ParseException
    # keep raw body
  end
  code = resp.status_code
  if 200 <= code < 300
    puts shown unless shown.empty?
    0
  else
    STDERR.puts "error: #{method} #{path.split('?').first} -> HTTP #{code}"
    STDERR.puts shown unless shown.empty?
    1
  end
end

if ARGV.empty? || %w[-h --help help].includes?(ARGV[0])
  puts USAGE
  exit(ARGV.empty? ? 2 : 0)
end
cmd = ARGV[0]
rest = ARGV[1..]
code = -1
case cmd
when "health"
  code = request("GET", "/api/health", auth: false) if rest.empty?
when "status", "peers", "logs"
  code = request("GET", "/api/#{cmd}", auth: true) if rest.empty?
when "add-peer"
  if rest.size == 2 || rest.size == 3
    payload = {"public_key" => rest[0], "allowed_ips" => rest[1]}
    payload["name"] = rest[2] if rest.size == 3
    code = request("POST", "/api/peers", auth: true, payload: payload)
  end
when "remove-peer"
  if rest.size == 1
    code = request("DELETE", "/api/peers/#{URI.encode_path_segment(rest[0])}",
      auth: true)
  end
when "sub"
  if rest.size == 1 || rest.size == 2
    fmt = rest[1]? || "plain"
    unless %w[plain clash singbox].includes?(fmt)
      STDERR.puts "error: format must be plain, clash or singbox"
      exit 2
    end
    code = request("GET",
      "/sub/#{URI.encode_path_segment(rest[0])}?format=#{fmt}", auth: false)
  end
end
if code < 0
  STDERR.puts USAGE
  exit 2
end
exit code
