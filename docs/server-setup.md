# Server setup — WireGuard on your own VPS

You need a Linux server (VPS) with a public IP. A small 1 CPU / 1 GB RAM instance is enough for a few users. Examples use Debian/Ubuntu; adapt package commands for other distros.

> Replace every placeholder (`vpn.example.com`, keys, IPs) with your own values. Never commit real private keys to Git.

## Option A — Manual install

```bash
sudo apt update && sudo apt install -y wireguard qrencode ufw
# Generate server keys (keep the private key secret!)
umask 077
wg genkey | sudo tee /etc/wireguard/server_private.key | wg pubkey | sudo tee /etc/wireguard/server_public.key
cat /etc/wireguard/server_public.key   # <-- put this in the panel as "Server public key"
```

Create `/etc/wireguard/wg0.conf` (see [`examples/server-wg0.conf.example`](../examples/server-wg0.conf.example)):

```ini
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = REPLACE_WITH_SERVER_PRIVATE_KEY
# NAT so clients can reach the internet through the server.
# Replace eth0 with your real interface: ip route get 1.1.1.1
PostUp = iptables -A FORWARD -i wg0 -j ACCEPT; iptables -t nat -A POSTROUTING -o eth0 -j MASQUERADE
PostDown = iptables -D FORWARD -i wg0 -j ACCEPT; iptables -t nat -D POSTROUTING -o eth0 -j MASQUERADE
```

Enable IP forwarding and start it:

```bash
echo 'net.ipv4.ip_forward=1' | sudo tee /etc/sysctl.d/99-wireguard.conf
sudo sysctl --system
sudo ufw allow 51820/udp
sudo ufw allow OpenSSH
sudo ufw enable
sudo systemctl enable --now wg-quick@wg0
sudo wg show
```

## Option B — One-command install script

[`examples/install-wireguard.sh`](../examples/install-wireguard.sh) automates Option A on Debian/Ubuntu. **Read it before running** — never pipe a script you haven't reviewed into a root shell.

```bash
# After downloading and reviewing the script:
sudo bash install-wireguard.sh
```

It installs WireGuard, generates server keys, writes a starter `wg0.conf`, enables forwarding + firewall rules, and prints the server public key for the panel. It does **not** create users — add them in the panel, then paste each `[Peer]` block into `wg0.conf`.

## Option C — Docker Compose

See [`examples/docker-compose.yml.example`](../examples/docker-compose.yml.example). In short:

```bash
mkdir -p ~/wireguard && cd ~/wireguard
# copy the example compose file here as docker-compose.yml, edit placeholders
docker compose up -d
docker compose logs -f
```

Docker needs the `NET_ADMIN` capability and IP forwarding on the host; some cheap VPS kernels lack the WireGuard module — then use Option A.

## Adding a user

1. In the panel: add the server once, then add the user (generate a key pair in the browser, or run `wg genkey | tee private.key | wg pubkey > public.key` and paste the keys in).
2. Give the user the `.conf` file or QR code from the panel's **Config & QR** tab.
3. On the server, paste the panel's **server-side `[Peer]` block** into `/etc/wireguard/wg0.conf`, then apply without dropping everyone:

```bash
sudo wg syncconf wg0 <(wg-quick strip wg0)
# or simply: sudo systemctl restart wg-quick@wg0
sudo wg show   # check the new peer + handshake after the client connects
```

Each user needs a unique IP inside the VPN subnet (the panel suggests the next free `10.8.0.x`).

## Renewing a user

Update the expiry date in the panel. If the user was already removed from the server, re-add their `[Peer]` block as above. Renewal in the panel alone does not change the server — that automation needs a backend.

## Removing / revoking a user

1. Delete (or disable) the user in the panel.
2. **On the server**, remove their `[Peer]` block from `wg0.conf` and run `sudo wg syncconf wg0 <(wg-quick strip wg0)`. Until you do this, their old config still works.
3. If a private key may have leaked, revoke immediately and issue a brand-new key pair — never reuse it.

## Updating

```bash
sudo apt update && sudo apt upgrade -y        # OS + WireGuard packages
sudo systemctl restart wg-quick@wg0           # if WireGuard was upgraded
```

Enable automatic security updates — see [security hardening](security-hardening.md). Back up `/etc/wireguard/` (encrypted!) before major changes.

## Checking health

```bash
sudo wg show                 # peers, handshakes, transferred bytes
sudo journalctl -u wg-quick@wg0 -n 50
ping 10.8.0.2                # a connected client's VPN IP
```
