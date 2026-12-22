# Client setup — all operating systems

First get the user's config from the panel (**Config & QR** tab): a `.conf` file and/or a QR code. Treat both as secrets — they contain the private key.

## Windows
1. Install the official **WireGuard** app from wireguard.com.
2. *Import tunnel(s) from file* → choose the `.conf`.
3. Click **Activate**. Optional kill switch: in the tunnel settings enable *Block untunneled traffic (kill-switch)*.

## macOS
1. Install **WireGuard** from the Mac App Store.
2. *Import tunnel(s) from file* → choose the `.conf` → **Activate**.
3. Optional: enable *On-Demand* so it reconnects automatically on Wi-Fi/cellular.

## Linux
```bash
sudo apt install -y wireguard        # Debian/Ubuntu (adapt for your distro)
sudo cp my-config.conf /etc/wireguard/wg0.conf
sudo chmod 600 /etc/wireguard/wg0.conf
sudo wg-quick up wg0                 # connect
sudo wg-quick down wg0               # disconnect
sudo systemctl enable wg-quick@wg0   # optional: start at boot
```

## Android
1. Install the official **WireGuard** app (Google Play / F-Droid).
2. Tap **+** → *Scan from QR code* (scan the panel QR) or *Import from file*.
3. Turn the tunnel on. Per-app split tunneling: tunnel settings → *All applications* → choose which apps use the VPN (see [split tunneling](split-tunneling-national-network.md)).

## iOS / iPadOS
1. Install **WireGuard** from the App Store.
2. Tap **+** → *Create from QR code* or *Create from file or archive*.
3. Turn the tunnel on; optionally enable *On-Demand* activation.

## ChromeOS
1. Install the **WireGuard** Android app from the Play Store (works on most Chromebooks).
2. Import via QR/file as on Android. Note: some ChromeOS versions route only Android-app traffic through Android VPNs — test with a "what is my IP" page in the browser.

## Routers (OpenWrt)
1. On the router: `opkg update && opkg install wireguard-tools luci-proto-wireguard qrencode` (then reboot).
2. LuCI → *Network → Interfaces → Add new interface* → protocol **WireGuard VPN**; fill in the private key, address (`10.8.0.x/32`) and DNS from the `.conf`.
3. Add a **Peer**: server public key, endpoint host/port, AllowedIPs `0.0.0.0/0`, PersistentKeepalive `25`, and enable *Route Allowed IPs*.
4. Assign the interface to the WAN firewall zone (or create a dedicated zone with masquerading) and test from a LAN device.

Router CPUs are often slow — expect lower speeds than on a phone/PC, especially without WireGuard hardware acceleration.

## Verify it works
- Visit an IP-check page: it should show the server's IP (full-tunnel mode).
- Run a DNS leak test (see [security hardening](security-hardening.md)).
- If the handshake never completes, see [FAQ & troubleshooting](faq-troubleshooting.md).
