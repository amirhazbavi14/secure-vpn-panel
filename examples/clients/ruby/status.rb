#!/usr/bin/env ruby
# frozen_string_literal: true

# Secure VPN Panel - complete Ruby client for the agent API.
# Stdlib only (net/http, json, uri).
# Subcommands: health, status, peers, logs,
#   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
#   sub <token> [plain|clash|singbox], --help
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
require 'net/http'
require 'json'
require 'uri'

BASE = (ENV['SVP_AGENT_URL'] || 'http://127.0.0.1:8787').sub(%r{/+\z}, '')
TOKEN = ENV['SVP_AGENT_TOKEN'] || ''
USAGE = <<~TEXT
  Usage: ruby status.rb <command> [args]
    health | status | peers | logs
    add-peer <pubkey> <allowed-ips> [name]
    remove-peer <pubkey>
    sub <token> [plain|clash|singbox]
    --help
  Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
TEXT

def request(method, path, auth: true, payload: nil)
  if auth && TOKEN.empty?
    warn 'error: SVP_AGENT_TOKEN is not set (required for this command)'
    return 2
  end
  uri = URI(BASE + path)
  klass = { 'GET' => Net::HTTP::Get, 'POST' => Net::HTTP::Post,
            'DELETE' => Net::HTTP::Delete }[method]
  req = klass.new(uri)
  req['Accept'] = 'application/json'
  req['Authorization'] = "Bearer #{TOKEN}" if auth
  if payload
    req['Content-Type'] = 'application/json'
    req.body = JSON.generate(payload)
  end
  begin
    res = Net::HTTP.start(uri.hostname, uri.port,
                          use_ssl: uri.scheme == 'https',
                          open_timeout: 15, read_timeout: 15) { |http| http.request(req) }
  rescue StandardError => e
    warn "error: cannot reach agent at #{BASE}: #{e.message}"
    return 1
  end
  shown = res.body.to_s.sub(/\n\z/, '')
  begin
    shown = JSON.pretty_generate(JSON.parse(res.body))
  rescue JSON::ParserError
    # keep raw body
  end
  code = res.code.to_i
  if (200...300).cover?(code)
    puts shown unless shown.empty?
    0
  else
    warn "error: #{method} #{path.split('?').first} -> HTTP #{code}"
    warn shown unless shown.empty?
    1
  end
end

cmd, *args = ARGV
if cmd.nil? || %w[-h --help help].include?(cmd)
  puts USAGE
  exit(cmd.nil? ? 2 : 0)
end

code =
  case cmd
  when 'health'
    args.empty? ? request('GET', '/api/health', auth: false) : nil
  when 'status', 'peers', 'logs'
    args.empty? ? request('GET', "/api/#{cmd}") : nil
  when 'add-peer'
    if [2, 3].include?(args.length)
      payload = { 'public_key' => args[0], 'allowed_ips' => args[1] }
      payload['name'] = args[2] if args.length == 3
      request('POST', '/api/peers', payload: payload)
    end
  when 'remove-peer'
    if args.length == 1
      request('DELETE', "/api/peers/#{URI.encode_www_form_component(args[0])}")
    end
  when 'sub'
    if [1, 2].include?(args.length)
      fmt = args[1] || 'plain'
      unless %w[plain clash singbox].include?(fmt)
        warn 'error: format must be plain, clash or singbox'
        exit 2
      end
      request('GET', "/sub/#{URI.encode_www_form_component(args[0])}?format=#{fmt}",
              auth: false)
    end
  end

if code.nil?
  warn USAGE
  exit 2
end
exit code
