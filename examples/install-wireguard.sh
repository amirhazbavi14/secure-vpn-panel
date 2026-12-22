#!/usr/bin/env bash
# Secure VPN Panel — WireGuard server installer for Debian/Ubuntu.
# REVIEW THIS SCRIPT BEFORE RUNNING. It makes system changes as root:
# installs packages, writes /etc/wireguard/wg0.conf, enables IP forwarding,
# adds ufw rules (OpenSSH + WireGuard UDP), and starts wg-quick@wg0.
set -euo pipefail

PORT="${WG_PORT:-51820}"
SUBNET="${WG_SUBNET:-10.8.0.1/24}"

if [ "$(id -u)" -ne 0 ]; then echo "Run as root: sudo bash install-wireguard.sh"; exit 1; fi
if [ -f /etc/wireguard/wg0.conf ]; then echo "/etc/wireguard/wg0.conf already exists — refusing to overwrite. Back it up and remove it first."; exit 1; fi

apt-get update
apt-get install -y wireguard qrencode ufw

umask 077
mkdir -p /etc/wireguard
wg genkey | tee /etc/wireguard/server_private.key | wg pubkey > /etc/wireguard/server_public.key
PRIVATE_KEY="$(cat /etc/wireguard/server_private.key)"
IFACE="$(ip route get 1.1.1.1 | awk '{for(i=1;i<=NF;i++) if($i=="dev") print $(i+1)}' | head -1)"
IFACE="${IFACE:-eth0}"

cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address = ${SUBNET}
ListenPort = ${PORT}
PrivateKey = ${PRIVATE_KEY}
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o ${IFACE} -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o ${IFACE} -j MASQUERADE

# Add one [Peer] block per user here (the panel generates them).
EOF
chmod 600 /etc/wireguard/wg0.conf

echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/99-wireguard.conf
sysctl --system >/dev/null

ufw allow OpenSSH
ufw allow "${PORT}/udp"
ufw --force enable

systemctl enable --now wg-quick@wg0

echo
echo "WireGuard is running on UDP port ${PORT} (interface ${IFACE})."
echo "Server public key (put this in the panel):"
cat /etc/wireguard/server_public.key
echo "Next: add users in the panel, paste each [Peer] block into /etc/wireguard/wg0.conf,"
echo "then run: wg syncconf wg0 <(wg-quick strip wg0)"
