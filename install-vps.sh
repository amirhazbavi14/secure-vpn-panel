#!/usr/bin/env bash
# Secure VPN Panel v2.5.1 - one-command VPS installer (Ubuntu/Debian).
# Run on your VPS as root:
#   curl -fsSL https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install-vps.sh | bash
# Options (env): SVP_WITH_XRAY=1 also installs Xray; SVP_PUBLIC_HOST=your.domain
# What it does: installs Python3+Node+Git, clones/updates the panel to
# /opt/secure-vpn-panel, installs the backend agent as systemd service
# svp-agent (127.0.0.1:8787, token generated once, env chmod 600), adds the
# `svp-panel` CLI command, daily auto-update timer. Idempotent: rerunning
# updates code and keeps your existing token/settings.
# Honest scope: the agent must sit behind HTTPS (Caddy/Nginx) before you
# expose it; open 443/tcp for Xray and keep 8787 closed to the internet.
set -euo pipefail

REPO_URL="https://github.com/amirhazbavi14/secure-vpn-panel.git"
INSTALL_DIR="/opt/secure-vpn-panel"
ENV_DIR="/etc/secure-vpn-panel"
ENV_FILE="$ENV_DIR/agent.env"
UNIT="/etc/systemd/system/svp-agent.service"
UPDATE_UNIT="/etc/systemd/system/svp-panel-update.service"
UPDATE_TIMER="/etc/systemd/system/svp-panel-update.timer"

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root: curl -fsSL <install-vps.sh URL> | sudo bash" >&2; exit 1
fi
if ! command -v apt-get >/dev/null 2>&1; then
  echo "This installer targets Ubuntu/Debian (apt). On other distros install" >&2
  echo "python3, nodejs, git manually, then see docs/install-all-os.md." >&2; exit 1
fi

echo "==> Installing Python3, Node.js, Git..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq python3 python3-tk nodejs git curl ca-certificates openssl >/dev/null
python3 --version; node --version || true

echo "==> Downloading / updating panel to $INSTALL_DIR..."
if [ -d "$INSTALL_DIR/.git" ]; then
  git -C "$INSTALL_DIR" pull --ff-only
else
  git clone "$REPO_URL" "$INSTALL_DIR"
fi

mkdir -p "$ENV_DIR" /var/lib/secure-vpn-panel
if [ ! -f "$ENV_FILE" ]; then
  echo "==> Generating agent token (shown once, save it)..."
  TOKEN="$(openssl rand -hex 32)"
  umask 077
  cat > "$ENV_FILE" <<EOF
SVP_AGENT_TOKEN=$TOKEN
SVP_AGENT_HOST=127.0.0.1
SVP_AGENT_PORT=8787
SVP_WG_IFACE=wg0
SVP_WG_CONF=/etc/wireguard/wg0.conf
SVP_AUDIT_LOG=/var/log/svp-agent.log
SVP_CORS_ORIGINS=
SVP_ONLINE_STORE=/var/lib/secure-vpn-panel/store.json
SVP_PUBLIC_HOST=${SVP_PUBLIC_HOST:-vpn.example.com}
SVP_XRAY_PORT=443
SVP_XRAY_SNI=www.speedtest.net
SVP_REALITY_PBK=
SVP_REALITY_SID=
SVP_WG_PUBLIC_KEY=
SVP_WG_PORT=51820
SVP_DNS=1.1.1.1
EOF
  chmod 600 "$ENV_FILE"
  echo "------------------------------------------------------------"
  echo "AGENT TOKEN (copy it into the panel VPS tab, shown once):"
  echo "$TOKEN"
  echo "------------------------------------------------------------"
else
  echo "==> Keeping existing agent settings/token in $ENV_FILE"
fi

echo "==> Installing svp-agent systemd service..."
cat > "$UNIT" <<EOF
[Unit]
Description=Secure VPN Panel backend agent
After=network.target

[Service]
Type=simple
EnvironmentFile=$ENV_FILE
ExecStart=/usr/bin/python3 $INSTALL_DIR/backend/agent.py
Restart=on-failure
RestartSec=3
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF

echo "==> Adding svp-panel CLI command + daily auto-update timer..."
cat > /usr/local/bin/svp-panel <<EOF
#!/usr/bin/env bash
exec python3 $INSTALL_DIR/panel.py "\$@"
EOF
chmod +x /usr/local/bin/svp-panel
cat > "$UPDATE_UNIT" <<EOF
[Unit]
Description=Secure VPN Panel auto-update

[Service]
Type=oneshot
ExecStart=/usr/bin/git -C $INSTALL_DIR pull --ff-only
ExecStart=/bin/systemctl restart svp-agent
EOF
cat > "$UPDATE_TIMER" <<'EOF'
[Unit]
Description=Daily Secure VPN Panel auto-update

[Timer]
OnCalendar=daily
Persistent=true

[Install]
WantedBy=timers.target
EOF

systemctl daemon-reload
systemctl enable --now svp-agent
systemctl enable --now svp-panel-update.timer

if [ "${SVP_WITH_XRAY:-0}" = "1" ]; then
  echo "==> Installing Xray (official XTLS installer)..."
  bash "$INSTALL_DIR/examples/install-xray.sh" || \
    echo "Xray install needs attention; see docs/xray.md" >&2
fi

sleep 1
echo "==> Agent health check:"
curl -fsS http://127.0.0.1:8787/api/health || echo "(agent not answering yet: journalctl -u svp-agent -n 50)"
echo
echo "Done. Next steps:"
echo " 1. Edit $ENV_FILE : set SVP_PUBLIC_HOST to your domain/IP,"
echo "    SVP_REALITY_PBK/SID from your Xray server, then: systemctl restart svp-agent"
echo " 2. Put HTTPS in front of the agent (Caddy/Nginx -> 127.0.0.1:8787)."
echo "    Do NOT open port 8787 to the internet. Open 443/tcp for Xray."
echo " 3. In the panel VPS tab enter https://your-domain + the agent token."
echo " 4. CLI here: svp-panel help   |   node $INSTALL_DIR/panel-cli.js help"
