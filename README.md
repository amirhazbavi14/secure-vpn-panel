# Secure VPN Panel

A multilingual, open-source **management panel for your own VPN server** — build and manage WireGuard users, generate client configs and QR codes, track expiry dates and traffic limits, and follow complete setup tutorials for every major operating system.

**Languages:** English (main/default) · فارسی (Persian, RTL) · العربية (Arabic, RTL) · Español · Deutsch · Русский (core UI strings)

## ⚠️ Honest scope — read this first

- This panel **does not provide a VPN connection, servers, or accounts by itself**. You need your own server/VPS (see the [server setup tutorial](docs/server-setup.md)).
- It is a **static web app**: all data (servers, users, keys) is stored only in your browser's `localStorage`. Nothing is sent anywhere.
- There is **no real login/authentication** in a static page. If you deploy it anywhere reachable, put it behind proper authentication (see [security hardening](docs/security-hardening.md)) and **never publish real private keys** — configs, QR codes and JSON backups all contain them.
- Expiry dates, traffic limits, disabling users, ping/status and the activity log are **panel records**. Automatically enforcing them (cutting off an expired user, measuring real traffic, real ping/monitoring) requires a backend agent on the server — the docs explain what that involves.
- No tool can guarantee bypassing filtering, guaranteed access to any national/domestic network, or absolute security. Results depend on your server location, network, and local laws. Use VPNs legally and responsibly.

## Features

- 📊 Dashboard: total/active/expired/disabled users, server count, expiring-soon warnings
- 🖥️ Server management + 👥 user/client management (add/edit/delete, search & filter, notes)
- ⏳ Expiry dates with countdown, traffic limit/used fields, active/expired/disabled status
- 🔑 WireGuard config generator: `.conf` download, copy-to-clipboard, server-side `[Peer]` block, **QR code generated locally in the browser** (no CDN, works offline), optional in-browser key-pair generation (where the browser supports X25519)
- 📦 Bulk export of all configs, JSON backup/restore (import/export), print user card
- 🌗 Dark mode, 📱 responsive mobile layout, ♿ accessible labels & focus states, ⌨️ keyboard shortcuts (`1`–`7` tabs, `/` search, `d` dark mode)
- 🧮 Extras: data-usage estimator, CIDR/IP helper, config validation with helpful errors, clearly-labeled demo data
- ⚙️ Settings: panel name, default DNS, MTU, port, keepalive
- 📲 PWA manifest + offline cache basics — installable as an app, works offline after first load
- 🧭 Split-tunneling guidance for domestic (national network) routes
- 📚 Complete tutorials: server setup (manual, Docker, install script), clients for **Windows, macOS, Linux, Android, iOS, ChromeOS and OpenWrt routers**, security hardening, other protocols (OpenVPN, Xray/VLESS, Shadowsocks, IKEv2), FAQ & troubleshooting

## Quick start

1. **Get a server** (a small Linux VPS is enough) and install WireGuard — follow [docs/server-setup.md](docs/server-setup.md).
2. **Open the panel**: either the GitHub Pages site for this repo, or download the repo and open `index.html` locally.
3. Add your server (endpoint + server public key), add a user, then download the `.conf` or scan the QR code with the WireGuard app on the user's device.
4. Paste the generated `[Peer]` block into the server's `wg0.conf` and restart WireGuard (`sudo systemctl restart wg-quick@wg0`).

## Documentation

| Guide | What it covers |
|---|---|
| [Server setup](docs/server-setup.md) | WireGuard on a Linux VPS, Docker Compose, one-command install script, adding/removing/renewing/revoking users, updates |
| [Client setup](docs/client-setup.md) | Windows, macOS, Linux, Android, iOS, ChromeOS, OpenWrt routers |
| [Security hardening](docs/security-hardening.md) | Firewall, fail2ban, kill switch per OS, DNS/IPv6 leak prevention, key rotation, backups, monitoring, panel authentication/MFA |
| [Split tunneling & national network](docs/split-tunneling-national-network.md) | Domestic routes direct + other traffic via VPN, per-app split tunneling, DNS choices, troubleshooting |
| [Other protocols](docs/protocols.md) | OpenVPN, Xray/VLESS, Shadowsocks templates, IKEv2 notes |
| [FAQ & troubleshooting](docs/faq-troubleshooting.md) | Connection fails, handshake errors, slow speed, MTU, speed-test guidance |
| [README.fa.md](README.fa.md) | راهنمای فارسی |

Templates with placeholders only live in [`examples/`](examples/) — no real keys or addresses.

## What needs a real backend/server

| Capability | Static panel | Needs backend |
|---|---|---|
| Manage users/servers, generate configs & QR | ✅ | |
| Expiry/traffic records & warnings | ✅ (records) | ✅ to auto-enforce/cut off |
| Real traffic measurement | manual field | ✅ |
| Real server ping/status/monitoring | manual note | ✅ |
| Login, MFA, multi-admin | ❌ (deploy behind auth) | ✅ |
| Actually providing the VPN connection | ❌ | ✅ your VPS |

## Roadmap (weekly updates)

This project is updated weekly. Planned next: more UI languages, traffic charts, server health-check helper, one-click user renewal, template presets for more protocols, and a small optional backend agent design for enforcing expiry/traffic. See [CHANGELOG.md](CHANGELOG.md).

## Contributing & security

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). The bundled QR generator (`assets/qrcode.js`) is by Kazuhiko Arase, also MIT-licensed (attribution kept in the file).
