<p align="center">
  <img src="assets/banner.svg" alt="Secure VPN Panel" width="100%">
</p>

<h1 align="center">Secure VPN Panel</h1>

<p align="center"><strong>🔐 Your own VPN, beautifully managed — in 8 languages 🌍</strong></p>

<p align="center">
  <a href="README.md" style="outline:3px solid #f59e0b;border-radius:6px"><img alt="🇬🇧 English" src="https://img.shields.io/badge/English-2563eb?style=for-the-badge"></a>
  <a href="README.fa.md"><img alt="🇮🇷 فارسی" src="https://img.shields.io/badge/%D9%81%D8%A7%D8%B1%D8%B3%DB%8C-16a34a?style=for-the-badge"></a>
  <a href="README.ar.md"><img alt="🇸🇦 العربية" src="https://img.shields.io/badge/%D8%A7%D9%84%D8%B9%D8%B1%D8%A8%D9%8A%D8%A9-0ea5a4?style=for-the-badge"></a>
  <a href="README.es.md"><img alt="🇪🇸 Español" src="https://img.shields.io/badge/Espa%C3%B1ol-dc2626?style=for-the-badge"></a>
  <a href="README.de.md"><img alt="🇩🇪 Deutsch" src="https://img.shields.io/badge/Deutsch-334155?style=for-the-badge"></a>
  <a href="README.ru.md"><img alt="🇷🇺 Русский" src="https://img.shields.io/badge/%D0%A0%D1%83%D1%81%D1%81%D0%BA%D0%B8%D0%B9-7c3aed?style=for-the-badge"></a>
</p>

<p align="center">
  <img alt="Version 1.2.0 Stable" src="https://img.shields.io/badge/version-1.2.0%20Stable-blue?style=for-the-badge">
  <img alt="MIT License" src="https://img.shields.io/badge/license-MIT-green?style=for-the-badge">
  <img alt="8 languages" src="https://img.shields.io/badge/languages-8-orange?style=for-the-badge">
  <img alt="All platforms" src="https://img.shields.io/badge/platforms-Windows%20%7C%20macOS%20%7C%20Linux%20%7C%20Android%20%7C%20iOS-0ea5a4?style=for-the-badge">
  <img alt="Weekly updates" src="https://img.shields.io/badge/updates-weekly-purple?style=for-the-badge">
</p>

<p align="center"><strong>🌐 Live panel: <a href="https://amirhazbavi14.github.io/secure-vpn-panel/">https://amirhazbavi14.github.io/secure-vpn-panel/</a></strong></p>

A multilingual, open-source **management panel for your own VPN server**: create WireGuard users, generate client configs and QR codes, track expiry dates and traffic limits, and follow complete setup tutorials for every major operating system.

## ✨ Features

| | | |
|---|---|---|
| 📊 | **Dashboard** | Users, active/expired/disabled counts, servers and expiring-soon warnings at a glance |
| 👥 | **User & server management** | Add, edit, search, filter, notes, status and expiry countdown |
| 🔑 | **WireGuard config generator** | `.conf` download, copy buttons, server `[Peer]` block and in-browser key generation |
| 📱 | **QR codes, offline** | Generated locally in your browser — no CDN, no tracking, works offline |
| 🧭 | **Split tunneling** | Domestic (national-network) routes direct, everything else through the VPN |
| 🛡️ | **Security guides** | Kill switch, DNS/IPv6 leak prevention, firewall, fail2ban and key rotation |
| 🌍 | **8 languages** | English (main), Persian, Arabic, Spanish, German and Russian — RTL included |
| 📲 | **Installable PWA** | Auto light/dark, mobile layout, keyboard shortcuts and offline cache |
| 🧾 | **Logs & errors + self-check** | Error capture with filter/search/export, health checks, corrupt-data recovery |
| 🚇 | **Tunnel builder** | SSH, WireGuard site-to-site, Cloudflare Tunnel, FRP and wstunnel configs |

## 🖼️ Panel preview

<p align="center">
  <img src="assets/panel-preview.svg" alt="Secure VPN Panel dashboard preview" width="100%">
</p>

## 🚀 Quick start

1. **Get a server** — a small Linux VPS is enough — and install WireGuard with the [server setup tutorial](docs/server-setup.md).
2. **Open the panel** on the GitHub Pages site for this repo, or download the repo and open `index.html` locally.
3. Add your server and a user, then download the `.conf` file or scan the QR code with the WireGuard app.
4. Paste the generated `[Peer]` block into the server `wg0.conf` and restart WireGuard — **or connect the panel to your VPS** with the backend agent and push users with one click: [VPS connection guide](docs/vps-connection.md).

## 📚 Documentation

| | |
|---|---|
| [🖥️ VPS connection](docs/vps-connection.md) | Install the backend agent, HTTPS proxy, connect the panel, push users as peers |
| [🚇 Tunnels](docs/tunnels.md) | SSH, WireGuard site-to-site, Cloudflare, FRP, wstunnel — setup + security |
| [📖 Glossary](docs/glossary.md) | Plain-language terms (EN + FA) |
| [🗺️ Roadmap](ROADMAP.md) | All 200 requested features: ✅ done / 🟡 partial / 🖥️ backend / 📅 planned |
| [Server setup](docs/server-setup.md) | WireGuard on a Linux VPS, Docker, install script, add/remove/renew/revoke users |
| [Client setup](docs/client-setup.md) | Windows, macOS, Linux, Android, iOS, ChromeOS and OpenWrt routers |
| [Security hardening](docs/security-hardening.md) | Firewall, fail2ban, kill switch, DNS/IPv6 leaks, backups, panel authentication |
| [Split tunneling & national network](docs/split-tunneling-national-network.md) | Domestic routes, per-app split tunneling, DNS choices, troubleshooting |
| [Other protocols](docs/protocols.md) | OpenVPN, Xray/VLESS, Shadowsocks templates and IKEv2 notes |
| [FAQ & troubleshooting](docs/faq-troubleshooting.md) | Handshake errors, slow speed, MTU and speed-test guidance |

## 💻 Supported platforms & protocols

| 🖥️ Windows | 🍎 macOS | 🐧 Linux | 🤖 Android | 📱 iOS | 🌐 ChromeOS | 📡 OpenWrt |
|---|---|---|---|---|---|---|
| ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ |

**Protocols:** WireGuard ⭐ · OpenVPN · Xray/VLESS · Shadowsocks · IKEv2

## ⚠️ Honest scope — read this first

- This panel **does not provide a VPN connection, servers, or accounts by itself** — you need your own server/VPS.
- It is a **static web app**: data stays in your browser (`localStorage`) and is never sent anywhere. There is no real login in a static page, so deploy it behind proper authentication and **never publish real private keys**.
- Expiry/traffic/disabling are **panel records** until enforced on the server; the v1.1.0 backend agent ([docs](docs/vps-connection.md)) already handles live status, peers and traffic counters, and enforcement items are tracked in the [roadmap](ROADMAP.md).
- No tool can guarantee bypassing filtering, guaranteed national-network access, or absolute security. Use VPNs legally and responsibly. Templates in [`examples/`](examples/) contain placeholders only.

## 🗓️ Weekly updates

This project ships an update **every week**: new features, languages, guides and security improvements. See the [CHANGELOG](CHANGELOG.md) and the [200-feature roadmap](ROADMAP.md).

## 🤝 Contributing & license

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md). Licensed under [MIT](LICENSE); the bundled QR generator is by Kazuhiko Arase (MIT).
