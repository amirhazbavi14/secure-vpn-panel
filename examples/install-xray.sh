#!/usr/bin/env bash
# Secure VPN Panel — install Xray-core (VLESS + REALITY) on YOUR Linux VPS.
#
# What this script does (read it before running — you should):
#   1. Checks it runs as root on a systemd Linux server.
#   2. REFUSES to overwrite an existing /usr/local/etc/xray/config.json.
#   3. Installs Xray-core with the official XTLS installer:
#        https://github.com/XTLS/Xray-install
#   4. Generates REALITY x25519 keys, a shortId and a client UUID *on this
#      server only* (nothing secret is stored in the git repository).
#   5. Writes a VLESS-REALITY server config (dest/SNI www.speedtest.net:443
#      by default), validates it, and enables the `xray` systemd service.
#   6. Prints a client-link template. Replace YOUR_VPS_IP_OR_DOMAIN with
#      your server's address before importing it into a client app.
#
# Honest scope: this needs your own VPS outside the filtered network.
# REALITY mimics a real TLS site; no setup can guarantee it is never
# blocked. See docs/xray.md for SNI guidance and troubleshooting.
#
# Optional overrides:
#   SNI_HOST=www.example.com bash examples/install-xray.sh
#   XRAY_PORT=443            bash examples/install-xray.sh
set -euo pipefail

CONFIG="${XRAY_CONFIG:-/usr/local/etc/xray/config.json}"
SNI_HOST="${SNI_HOST:-www.speedtest.net}"
XRAY_PORT="${XRAY_PORT:-443}"
INSTALLER_URL="https://github.com/XTLS/Xray-install/raw/main/install-release.sh"

die() { echo "ERROR: $*" >&2; exit 1; }

# --- preflight ------------------------------------------------------------
[ "$(uname -s)" = "Linux" ] || die "This installer is for a Linux VPS."
[ "$(id -u)" -eq 0 ] || die "Please run as root: sudo bash examples/install-xray.sh"
command -v systemctl >/dev/null 2>&1 || die "systemd (systemctl) not found; install Xray manually (docs/xray.md)."
command -v curl >/dev/null 2>&1 || die "curl not found. Install it first (e.g. apt install -y curl)."

case "$XRAY_PORT" in
  ''|*[!0-9]*) die "XRAY_PORT must be a number, got: $XRAY_PORT" ;;
esac
case "$SNI_HOST" in
  ''|*[!A-Za-z0-9.-]*) die "SNI_HOST must be a plain hostname, got: $SNI_HOST" ;;
esac

if [ -e "$CONFIG" ]; then
  die "Refusing to overwrite existing $CONFIG. Back it up and remove it first if you really want a fresh install."
fi

# REALITY needs its port free; a web server already on 443 is the usual clash.
if command -v ss >/dev/null 2>&1; then
  if ss -ltn "sport = :$XRAY_PORT" 2>/dev/null | grep -q LISTEN; then
    die "TCP port $XRAY_PORT is already in use (ss -ltnp). Stop that service or set XRAY_PORT to a free port."
  fi
fi

# --- install Xray-core (official XTLS script) -----------------------------
echo "Installing Xray-core via the official XTLS installer..."
echo "  $INSTALLER_URL"
TMP_INSTALLER="$(mktemp)"
trap 'rm -f "$TMP_INSTALLER"' EXIT
curl -fsSL "$INSTALLER_URL" -o "$TMP_INSTALLER"
# Review tip: the downloaded script is at $TMP_INSTALLER during this run.
bash "$TMP_INSTALLER" install

XRAY_BIN="$(command -v xray || true)"
[ -n "$XRAY_BIN" ] || XRAY_BIN="/usr/local/bin/xray"
[ -x "$XRAY_BIN" ] || die "xray binary not found after install; check the installer output above."
echo "Installed: $("$XRAY_BIN" version 2>/dev/null | head -n 1 || echo "$XRAY_BIN")"

# The official installer may drop a default config. We already refused to
# run over a pre-existing config above, so anything here now is that fresh
# default: keep a copy, then write ours.
if [ -e "$CONFIG" ]; then
  cp -a "$CONFIG" "$CONFIG.installer-default.bak"
  echo "Saved installer default config as $CONFIG.installer-default.bak"
fi

# --- generate keys on this server only ------------------------------------
KEYS="$("$XRAY_BIN" x25519)"
# Output labels differ by version: "Private key:"/"Public key:" (older) or
# "PrivateKey:"/"Password:" (newer, Password = public key). Parse both.
PRIVATE_KEY="$(printf '%s\n' "$KEYS" | sed -n 's/^[Pp]rivate[ _]*[Kk]ey:[[:space:]]*//p' | head -n 1)"
PUBLIC_KEY="$(printf '%s\n' "$KEYS" | sed -n 's/^[Pp]ublic[ _]*[Kk]ey:[[:space:]]*//p; s/^[Pp]assword:[[:space:]]*//p' | head -n 1)"
[ -n "$PRIVATE_KEY" ] && [ -n "$PUBLIC_KEY" ] || die "Could not parse 'xray x25519' output; run it manually and fill templates/xray-config.example.json instead."

CLIENT_UUID="$("$XRAY_BIN" uuid | head -n 1)"
[ -n "$CLIENT_UUID" ] || die "Could not generate a UUID with 'xray uuid'."

if command -v openssl >/dev/null 2>&1; then
  SHORT_ID="$(openssl rand -hex 8)"
else
  SHORT_ID="$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
fi
[ -n "$SHORT_ID" ] || die "Could not generate a REALITY shortId."

# --- write server config ----------------------------------------------------
# Same shape as templates/xray-config.example.json (VLESS-REALITY inbound
# only), with the values generated above. The private key lives ONLY in
# this file on this server — never commit it, never share it.
echo "Writing $CONFIG (SNI/dest: $SNI_HOST:443, port: $XRAY_PORT)..."
mkdir -p "$(dirname "$CONFIG")"
umask 077
TMP_CONFIG="$(mktemp "$(dirname "$CONFIG")/.config.json.XXXXXX")"
trap 'rm -f "$TMP_INSTALLER" "$TMP_CONFIG"' EXIT
cat > "$TMP_CONFIG" <<EOF
{
  "log": { "loglevel": "warning" },
  "inbounds": [
    {
      "tag": "vless-reality",
      "port": $XRAY_PORT,
      "protocol": "vless",
      "settings": {
        "clients": [{ "id": "$CLIENT_UUID", "flow": "xtls-rprx-vision" }],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "reality",
        "realitySettings": {
          "show": false,
          "dest": "$SNI_HOST:443",
          "xver": 0,
          "serverNames": ["$SNI_HOST"],
          "privateKey": "$PRIVATE_KEY",
          "shortIds": ["$SHORT_ID"]
        }
      },
      "sniffing": { "enabled": true, "destOverride": ["http", "tls", "quic"] }
    }
  ],
  "outbounds": [
    { "tag": "direct", "protocol": "freedom" },
    { "tag": "block", "protocol": "blackhole" }
  ],
  "routing": {
    "domainStrategy": "IPIfNonMatch",
    "rules": [
      { "type": "field", "ip": ["geoip:private"], "outboundTag": "block" }
    ]
  }
}
EOF
chmod 600 "$TMP_CONFIG"

# Validate before putting it in place / starting the service.
if ! "$XRAY_BIN" run -test -config "$TMP_CONFIG" >/dev/null 2>&1 \
   && ! "$XRAY_BIN" -test -config "$TMP_CONFIG" >/dev/null 2>&1; then
  echo "Config validation failed; details:" >&2
  "$XRAY_BIN" run -test -config "$TMP_CONFIG" >&2 || true
  trap 'rm -f "$TMP_INSTALLER"' EXIT  # keep the bad config for inspection
  die "Not starting Xray with an invalid config. Temp file kept for inspection: $TMP_CONFIG"
fi
mv "$TMP_CONFIG" "$CONFIG"
chmod 600 "$CONFIG"
trap 'rm -f "$TMP_INSTALLER"' EXIT

# --- firewall + service -----------------------------------------------------
if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi '^Status: active'; then
  echo "ufw is active: allowing $XRAY_PORT/tcp..."
  ufw allow "$XRAY_PORT/tcp" || echo "WARNING: ufw allow failed; run it manually: ufw allow $XRAY_PORT/tcp" >&2
else
  echo "Firewall note: make sure TCP $XRAY_PORT is open, e.g.:  ufw allow $XRAY_PORT/tcp"
  echo "               (also check your cloud provider's security group / panel firewall)"
fi

systemctl daemon-reload
systemctl enable xray >/dev/null 2>&1 || true
systemctl restart xray
sleep 1
if systemctl is-active --quiet xray; then
  echo "xray service: active"
else
  systemctl --no-pager --lines=20 status xray || true
  die "xray service did not start. Logs: journalctl -u xray -n 50 --no-pager"
fi

# --- client link template ---------------------------------------------------
# The UUID / public key / shortId below were generated on this server and
# are safe to put in a client. The REALITY *private* key is NOT printed
# and must never leave $CONFIG.
cat <<EOF

==============================================================
 Xray VLESS-REALITY is running on port $XRAY_PORT (SNI: $SNI_HOST).

 Client link template — replace YOUR_VPS_IP_OR_DOMAIN first:

 vless://$CLIENT_UUID@YOUR_VPS_IP_OR_DOMAIN:$XRAY_PORT?encryption=none&flow=xtls-rprx-vision&security=reality&sni=$SNI_HOST&fp=chrome&pbk=$PUBLIC_KEY&sid=$SHORT_ID&type=tcp#SecureVPNPanel-Xray

 Values for the panel's Xray tab / manual client setup:
   UUID (id)    : $CLIENT_UUID
   Public key   : $PUBLIC_KEY   (pbk — safe for clients)
   ShortId (sid): $SHORT_ID
   SNI / dest   : $SNI_HOST / $SNI_HOST:443
   Flow         : xtls-rprx-vision

 Keep secret: the private key inside $CONFIG (chmod 600).
 Check:  systemctl status xray   |   journalctl -u xray -f
 Guide:  docs/xray.md
==============================================================
EOF
