#!/usr/bin/env bash
# Secure VPN Panel — install the VPS backend agent as a systemd service.
#
# What this script does (read it before running — you should):
#   1. Checks it runs as root on a systemd Linux VPS with python3.
#   2. REFUSES to overwrite an existing installation.
#   3. Copies backend/agent.py to /opt/secure-vpn-panel/agent.py
#   4. Generates a random API token, stores it in
#      /etc/secure-vpn-panel/agent.env (chmod 600), prints it ONCE.
#   5. Installs + starts the svp-agent systemd service (localhost only).
#
# After this, put an HTTPS reverse proxy in front (see docs/vps-connection.md)
# and connect from the panel's VPS tab. Never expose the agent plain.
set -euo pipefail

INSTALL_DIR=/opt/secure-vpn-panel
ENV_DIR=/etc/secure-vpn-panel
ENV_FILE="$ENV_DIR/agent.env"
UNIT=/etc/systemd/system/svp-agent.service
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root: sudo bash examples/install-agent.sh" >&2; exit 1
fi
command -v python3 >/dev/null || { echo "python3 not found. Install it first." >&2; exit 1; }
command -v systemctl >/dev/null || { echo "systemd not found; run backend/agent.py manually instead." >&2; exit 1; }
[ -f "$SCRIPT_DIR/backend/agent.py" ] || { echo "backend/agent.py not found next to this script." >&2; exit 1; }

if [ -e "$ENV_FILE" ] || [ -e "$UNIT" ]; then
  echo "Refusing to overwrite an existing installation ($ENV_FILE / $UNIT)." >&2
  echo "To reinstall, back up and remove those files first. Your old token stays valid until then." >&2
  exit 1
fi

echo "Installing agent to $INSTALL_DIR ..."
mkdir -p "$INSTALL_DIR" "$ENV_DIR"
cp "$SCRIPT_DIR/backend/agent.py" "$INSTALL_DIR/agent.py"
chmod 755 "$INSTALL_DIR/agent.py"

TOKEN="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
umask 077
cat > "$ENV_FILE" <<EOF
SVP_AGENT_TOKEN=$TOKEN
SVP_AGENT_HOST=127.0.0.1
SVP_AGENT_PORT=8787
SVP_WG_IFACE=wg0
SVP_WG_CONF=/etc/wireguard/wg0.conf
SVP_AUDIT_LOG=/var/log/svp-agent.log
# Set this to your panel origin, e.g. https://amirhazbavi14.github.io
SVP_CORS_ORIGINS=
# v2.3.0 online users / UUID / config (docs/online-vps.md) — fill these in:
SVP_ONLINE_STORE=/var/lib/secure-vpn-panel/store.json
SVP_PUBLIC_HOST=vpn.example.com
SVP_XRAY_PORT=443
SVP_XRAY_SNI=www.speedtest.net
SVP_REALITY_PBK=
SVP_REALITY_SID=
SVP_WG_PUBLIC_KEY=
SVP_WG_PORT=51820
SVP_DNS=1.1.1.1
EOF
mkdir -p /var/lib/secure-vpn-panel
chmod 600 "$ENV_FILE"

cat > "$UNIT" <<'EOF'
[Unit]
Description=Secure VPN Panel backend agent
After=network.target wg-quick@wg0.service
Wants=network.target

[Service]
Type=simple
EnvironmentFile=/etc/secure-vpn-panel/agent.env
ExecStart=/usr/bin/python3 /opt/secure-vpn-panel/agent.py
Restart=on-failure
RestartSec=3
# Hardening (agent needs `wg` access; keep root only if your setup requires it)
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=full
ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now svp-agent.service
sleep 1
systemctl --no-pager --lines=5 status svp-agent.service || true

echo
echo "=============================================================="
echo " Agent installed and listening on 127.0.0.1:8787 (localhost)."
echo " Your API token (shown ONCE — save it now):"
echo
echo "   $TOKEN"
echo
echo " Next: put HTTPS in front of it and connect from the panel."
echo " Guide: docs/vps-connection.md"
echo "=============================================================="
