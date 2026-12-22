# Changelog

All notable changes to Secure VPN Panel. Updates ship weekly.

## [1.0.1] - 2026-12-22
### Changed
- README redesigned: banner image, panel preview illustration, badges, feature table and prominent language buttons at the top of every README
- README now available in all 6 panel languages: English (main, `README.md`), Persian (`README.fa.md`), Arabic (`README.ar.md`), Spanish (`README.es.md`), German (`README.de.md`) and Russian (`README.ru.md`), each linking to the others
- Added `assets/banner.svg` and `assets/panel-preview.svg`

## [1.0.0] - 2026-12-22
### Added
- Multilingual static panel: English (default), Persian (RTL), Arabic (RTL), Spanish, German, Russian (core strings)
- Dashboard statistics, expiring-soon warnings, activity log (local)
- Server and user/client management with search, filter, notes, status (active/expired/disabled), expiry countdown, traffic limit/used fields
- WireGuard config generator: .conf download, copy buttons, server [Peer] block, local QR code (vendored MIT qrcode.js, no CDN), in-browser key generation where supported, config validation
- Bulk export, JSON backup/restore, print user card, clearly-labeled demo data
- Settings (panel name, DNS, MTU, port, keepalive), dark mode, keyboard shortcuts, data-usage estimator, CIDR helper
- PWA manifest + offline cache basics, responsive/accessible layout
- Full docs: server setup (manual/Docker/install script), clients for Windows/macOS/Linux/Android/iOS/ChromeOS/OpenWrt, security hardening, split tunneling & national-network routes, OpenVPN/Xray-VLESS/Shadowsocks/IKEv2 templates, FAQ & troubleshooting
- README (English + Persian), LICENSE (MIT), CONTRIBUTING, SECURITY

### Known limits
- Static panel: no login, data in browser only; expiry/traffic/ping are records, enforcement needs a backend (documented).
