#!/usr/bin/env bash
# Secure VPN Panel - complete Bash client for the agent API (curl).
# Subcommands: health, status, peers, logs,
#   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
#   sub <token> [plain|clash|singbox], --help
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; passed to curl via a config
# file on stdin so it never appears in the process list or output).
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
set -uo pipefail

base="${SVP_AGENT_URL:-http://127.0.0.1:8787}"
base="${base%/}"
token="${SVP_AGENT_TOKEN:-}"

usage() {
  cat <<'EOF'
Usage: status.sh <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
EOF
}

# Percent-encode one path segment (RFC 3986 unreserved chars pass through).
urlencode() {
  local s="$1" out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      [A-Za-z0-9._~-]) out+="$c" ;;
      *) printf -v c '%%%02X' "'$c"; out+="$c" ;;
    esac
  done
  printf '%s' "$out"
}

# Minimal JSON string escaping for the add-peer payload.
json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"; s="${s//$'\r'/\\r}"; s="${s//$'\t'/\\t}"
  printf '%s' "$s"
}

# request METHOD PATH AUTH(0|1) [JSON_BODY]
request() {
  local method="$1" path="$2" auth="$3" body="${4:-}"
  if [[ "$auth" == 1 && -z "$token" ]]; then
    echo "error: SVP_AGENT_TOKEN is not set (required for this command)" >&2
    return 2
  fi
  local -a args=(--silent --show-error --max-time 15 -X "$method"
                 -H 'Accept: application/json'
                 -w $'\n%{http_code}')
  if [[ -n "$body" ]]; then
    args+=(-H 'Content-Type: application/json' --data "$body")
  fi
  local out code
  if [[ "$auth" == 1 ]]; then
    # Header via stdin config: keeps the token out of `ps` output.
    local esc="${token//\\/\\\\}"; esc="${esc//\"/\\\"}"
    out="$(printf 'header = "Authorization: Bearer %s"\n' "$esc" |
           curl -K - "${args[@]}" "${base}${path}")" || {
      echo "error: cannot reach agent at ${base}" >&2; return 1; }
  else
    out="$(curl "${args[@]}" "${base}${path}")" || {
      echo "error: cannot reach agent at ${base}" >&2; return 1; }
  fi
  code="${out##*$'\n'}"
  out="${out%$'\n'*}"
  if [[ "$code" =~ ^2 ]]; then
    [[ -n "$out" ]] && printf '%s\n' "$out"
    return 0
  fi
  echo "error: ${method} ${path%%\?*} -> HTTP ${code}" >&2
  [[ -n "$out" ]] && printf '%s\n' "$out" >&2
  return 1
}

cmd="${1:-}"
case "$cmd" in
  -h|--help|help) usage; exit 0 ;;
  "") usage >&2; exit 2 ;;
  health)  [[ $# -eq 1 ]] && request GET /api/health 0 ;;
  status|peers|logs) [[ $# -eq 1 ]] && request GET "/api/${cmd}" 1 ;;
  add-peer)
    if [[ $# -eq 3 || $# -eq 4 ]]; then
      payload="{\"public_key\":\"$(json_escape "$2")\",\"allowed_ips\":\"$(json_escape "$3")\""
      [[ $# -eq 4 ]] && payload+=",\"name\":\"$(json_escape "$4")\""
      payload+="}"
      request POST /api/peers 1 "$payload"
    else usage >&2; exit 2; fi ;;
  remove-peer)
    if [[ $# -eq 2 ]]; then request DELETE "/api/peers/$(urlencode "$2")" 1
    else usage >&2; exit 2; fi ;;
  sub)
    if [[ $# -eq 2 || $# -eq 3 ]]; then
      fmt="${3:-plain}"
      case "$fmt" in plain|clash|singbox) ;;
        *) echo "error: format must be plain, clash or singbox" >&2; exit 2 ;;
      esac
      request GET "/sub/$(urlencode "$2")?format=${fmt}" 0
    else usage >&2; exit 2; fi ;;
  *) usage >&2; exit 2 ;;
esac
