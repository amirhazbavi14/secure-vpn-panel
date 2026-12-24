#!/usr/bin/env bash
# Secure VPN Panel — Bash API client example (health + status check).
# Usage: SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=... ./status.sh
# Exits non-zero if either request fails or returns a non-2xx status (curl -f).
set -euo pipefail

base="${SVP_AGENT_URL:-http://127.0.0.1:8787}"
base="${base%/}"
token="${SVP_AGENT_TOKEN:-}"

if [[ -z "$token" ]]; then
  echo "warning: SVP_AGENT_TOKEN is not set; /api/status will likely return 401" >&2
fi

echo "GET ${base}/api/health"
curl --fail --silent --show-error --max-time 15 "${base}/api/health"
echo

echo "GET ${base}/api/status"
curl --fail --silent --show-error --max-time 15 \
  -H "Authorization: Bearer ${token}" \
  "${base}/api/status"
echo
