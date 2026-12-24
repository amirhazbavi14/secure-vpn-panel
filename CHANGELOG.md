# Changelog

All notable changes to Secure VPN Panel. Updates ship weekly.

## [Unreleased]

- **🖥️ Graphical Windows panel with a real built-in terminal**
  (`panel-gui.ps1`, native WPF from PowerShell 5.1, no HTML/browser,
  Persian RTL dark UI): dashboard, users (add/remove, UUID), servers,
  VLESS+REALITY generator (SNI `www.speedtest.net`), WireGuard config
  (honest placeholder keys), subscription links, sales plans/orders,
  VPS Online (agent health/status/online/create user/get config;
  token typed in GUI, never saved), locations, logs, help — plus a
  **real PowerShell terminal tab** (async process in the panel folder,
  stdout/stderr + exit code, ↑/↓ history, stop/clear, quick buttons
  for `panel.ps1` subcommands). Shares the local JSON store with the
  terminal edition. `install.ps1` Desktop/Start Menu shortcut now
  launches the GUI hidden-console style and the installer opens the
  GUI; `panel.ps1` stays as the terminal alternative. README EN/FA
  updated. (No version bump: Windows GUI/installer addition only,
  panel stays v2.3.0.)

- **⌨️ Terminal panel for Windows** (`panel.ps1`, no HTML/browser):
  interactive menu + CLI subcommands (dashboard, servers, users,
  UUID, VLESS+REALITY link with SNI `www.speedtest.net`, WireGuard
  config, subscription links, locations, plans/orders/sales, logs,
  VPS agent health/status/online/add-user/config; token prompted,
  never saved). Local JSON store in
  `%USERPROFILE%\secure-vpn-panel-data`. `install.ps1` now creates a
  **Desktop + Start Menu shortcut** and launches the terminal panel
  instead of opening `index.html`. All commands documented in
  README EN/FA. (No version bump: terminal/installer addition only,
  panel stays v2.3.0.)

- **🪟 Windows one-command installer** (`install.ps1` in the repo root):
  `irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex`
  in PowerShell installs Git via winget if missing (per-user, no admin,
  clear message if winget is absent), clones the panel to
  `%USERPROFILE%\secure-vpn-panel` or updates it with `git pull`, then
  opens `index.html` in the default browser. Idempotent; no ZIP needed.
  Documented in README EN/FA quick start. (No version bump: installer
  addition only, panel stays v2.3.0.)

## [2.3.0] - 2026-12-24 — Online / VPS Live: server UUID + online config

- **🟢 Online users on the VPS** (Python + Node agents, same API): users
  persist in a JSON store on the server (`SVP_ONLINE_STORE`, atomic
  writes, chmod 600). `POST /api/online-users` creates a user with a
  **UUID generated online by the VPS**; `POST /api/uuid` generates a bare
  UUID; full CRUD (`GET/PUT/PATCH/DELETE /api/online-users/<uuid>`).
- **📄 Online config from the server**
  (`GET /api/online-users/<uuid>/config`): VLESS+REALITY link (default
  SNI `www.speedtest.net`, env `SVP_PUBLIC_HOST/SVP_REALITY_PBK/SID`),
  WireGuard `.conf` text, Xray client JSON, server client entry, and a
  subscription path — `/sub/<token>` now also serves plain/clash/singbox
  subscriptions **from the online store** (disabled/expired → 404).
- **Live online status** (`GET /api/online` + `POST /api/heartbeat`):
  Xray stats JSON proxy (`SVP_XRAY_STATS_URL`) / WireGuard handshake /
  heartbeat signals; honest `unknown` when no signal exists.
- **Panel 🟢 Online / VPS Live tab**: create user online, list with
  status dot + last seen, config + QR, copy VLESS/subscription, download
  WireGuard/Xray config, enable/disable/delete online, auto-refresh.
- **Docs/install**: new `docs/online-vps.md` (EN + FA), API reference and
  agent READMEs updated, `install-agent.sh` writes the online env vars,
  fresh panel preview (v2.3.0), README EN/FA + badges refreshed.
- **Roadmap**: ✅ 37 done · 🟡 79 partial · 🖥️ 34 needs backend/VPS · 📅 50 planned (#15, #64, #151 → ✅).
- Honest scope: real online operation needs your own VPS with the agent
  (HTTPS) + Xray/WireGuard installed; placeholders are shown until
  `SVP_PUBLIC_HOST`/`SVP_REALITY_PBK` are set on the server.

## [2.2.0] - 2026-12-24 — Xray (SNI speedtest.net) + sales panel

- **⚡ Xray tab**: VLESS+REALITY link generator with **default SNI
  `www.speedtest.net`** (editable + presets), browser UUID and X25519
  REALITY keypair generation (private key only in the server-config
  output, never stored), shortId, flow `xtls-rprx-vision`, fingerprint
  choices; VMess-WS, Trojan and Shadowsocks link generators; full Xray
  server `config.json` generator (VLESS-REALITY dest `www.speedtest.net:443`,
  VMess-WS, Trojan, SS inbounds; freedom/block outbounds; routing with
  optional private-IP/ad blocking; stats/API). Copy/download/QR, and
  one-click add to Subscription — Xray links now flow into base64,
  Clash/Mihomo and sing-box subscription outputs.
- **🖥️ Xray on the server**: `examples/install-xray.sh` (official XTLS
  installer, refuses overwrite, generates keys on the server),
  `templates/xray-config.example.json`, `docs/xray.md` (EN + FA: SNI
  guidance, client apps, troubleshooting). Agents report Xray service
  status when present.
- **🛒 Sales panel**: full plan management (price/currency/days/traffic/
  devices), orders (pending/paid/active/expired/cancelled, printable
  invoice, renew flow that extends the linked user), coupons
  (%/fixed + expiry + usage), resellers (balance, commission %,
  per-reseller sales), free-trial generator, revenue dashboard
  (today/week/month + 7-day chart + top plans), storefront template
  (`templates/storefront.html`) and customer self-service template
  (`templates/customer.html`), `docs/sales.md` with honest payment
  guidance (ZarinPal/Stripe/crypto need merchant account + backend
  verification; no real keys in repo).
- Honest scope: sales records are local bookkeeping; real payment
  verification, automatic activation and enforcement need a backend/VPS.
  Xray needs your own VPS to actually serve clients.

## [2.1.0] - 2026-12-24 — Subscription links, domain, Cloudflare, locations, all languages

- **🔗 Subscription links**: new Subscription tab builds base64
  (v2ray-style), Clash/Mihomo YAML, sing-box JSON and plain config lists
  per user across selected servers/locations, with extra protocol links,
  a crypto-random secret token (regenerate = revoke), subscription URL
  `https://sub.<domain>/sub/<token>` + QR, and one-click Cloudflare KV /
  agent hosting JSON.
- **☁️ Cloudflare**: `cloudflare/worker.js` (+ wrangler example + README)
  serves `/sub/<token>` from KV/env with `subscription-userinfo`,
  profile title and no-store caching; `docs/domain-cloudflare.md` (EN +
  FA steps) covers custom domain, DNS records (panel/VPS/sub/agent),
  GitHub Pages domain, Cloudflare Tunnel, SSL Full (Strict), cache
  bypass and WAF. Panel Settings gained domain/sub-domain/path/zone.
- **Agent/PHP subscription endpoints**: `GET /sub/<token>` in the Node
  and Python agents and the PHP edition (token map from env/file,
  constant-time compare, format variants, no token in logs).
- **📍 Server location picker**: 51 country—city locations with flag and
  region (Europe/Middle East/Asia/America/Africa/Oceania), custom
  location text, region filter + location sort, flag/city in server
  lists and in config/subscription remarks. Honest note: location is
  where the VPS actually is; picking it does not move the server.
- **💻 All 40 programming languages deepened**: every
  `examples/clients/<language>/` is now a complete client
  (health/status/peers/logs, add/remove peer, subscription fetch) or an
  expanded real artifact where HTTP is impractical, each with run
  instructions; tested where toolchains exist, honestly marked otherwise.
- **🌍 18 panel languages** (added Italian, Portuguese, Dutch, Polish,
  Ukrainian, Japanese, Korean, Chinese, Hindi, Urdu RTL; core strings,
  English fallback) and **18 README languages** with language buttons
  linking all of them.
- Roadmap: ✅ 29 done · 🟡 80 partial · 🖥️ 39 backend/VPS · 📅 52 planned.

## [2.0.0] - 2026-12-24 — Multi-stack

- **Five stacks**: web panel + Python agent, **Node.js agent**
  (`backend-node/`, zero-dependency, same API, live-tested), **PHP edition**
  (`php/`, login + CSRF + user/server CRUD for shared hosting), **C# CLI**
  (`csharp/`, .NET 8 agent client + config generator) and **C++ helper**
  (`cpp/`, native `svp-tool`: config/CIDR/next-IP/log tools, compiled and
  smoke-tested). Honest notes: PHP and C# could not be compiled in the build
  environment (no php/dotnet there); C#/C++ are clients/helpers, not servers.
- **🧩 Stacks tab** in the panel linking every edition and when to use it.
- **All 40 programming languages written**: runnable client/example for
  every language in `examples/clients/<language>/` (API clients; Assembly
  raw-syscall client, SQL schema+queries, Solidity registry, Fortran config
  validator, WebAssembly CIDR module, HTML/CSS status page), plus the
  `docs/programming-languages.md` map distinguishing full editions from
  examples. Tested where toolchains exist (JS/TS/Python/C/C++/Perl/Bash/
  Assembly/SQL/Wasm); the rest are written to stdlib APIs, uncompiled here.
- **Complete installation tutorial** (`docs/install-complete.md`, EN + FA
  step-by-step): panel, WireGuard, Python/Node agents, PHP, C#, C++,
  Docker, HTTPS proxy, VPS connection, tunnels, clients, update, backup,
  uninstall, troubleshooting.
- **Agent API reference** (`docs/api.md`).
- **New MD**: README.md and README.fa.md rewritten fresh for v2 (stack
  comparison table, quick starts, roadmap counts); other language READMEs
  refreshed. New `RELEASE-CHECKLIST.md`: every update must update the MD
  files (README EN/FA, CHANGELOG, ROADMAP counts, version badges).
- Roadmap: ✅ 26 · 🟡 78 · 🖥️ 39 · 📅 57 (API docs + desktop CLI/helper
  items moved to partial).

## [1.2.0] - 2026-12-24 — Stable

- **Logs & errors tab**: captures uncaught errors, unhandled rejections, VPS
  attempts/results, config/import/export and user/server actions with
  time + level (info/warn/error), level filter, search, export, copy and
  clear. Last 500 entries kept locally; tokens/private keys are redacted and
  never logged.
- **Self-check / health panel**: local storage, crypto/X25519, service
  worker, network, data size and logged-error count with pass/fail.
- **Stability hardening**: corrupt stored data is backed up and recovered
  with a notice instead of crashing; import/CSV validation (shape, 5 MB cap,
  sanitized fields); storage-full, clipboard, download, popup-blocker and
  QR/validation failures now surface as friendly errors written to the log;
  VPS fetch timeout (15 s).
- **🚇 Tunnel builder**: generate SSH tunnels (SOCKS, local/remote forward,
  autossh), WireGuard site-to-site config pair, Cloudflare Tunnel config,
  FRP frps/frpc configs and wstunnel commands, with input validation,
  copy/download and logging. New guide: `docs/tunnels.md` (EN + FA summary).
- **More features**: auto light/dark theme (follow system), more keyboard
  shortcuts (1–9, l, b, ?), one-time config flag, per-device profile,
  scheduled on/off reminder fields, travel bundle export, glossary
  (`docs/glossary.md`), expanded FAQ.
- Backend agent: `GET /api/logs` (token required), per-request error guard so
  one bad request cannot crash the agent, stricter JSON body validation.
- Google Search Console verification meta tag added.

## [1.1.2] - 2026-12-24
### Added
- **SEO / Google discoverability:** descriptive page title and meta description (English + Persian), keywords, canonical URL, Open Graph and Twitter cards, `robots` meta, JSON-LD `SoftwareApplication` structured data, `robots.txt`, `sitemap.xml`, a visible honest "About" section on the panel page (English + Persian), and a prominent live-site link at the top of README.md / README.fa.md.
- Version 1.1.2 (panel, service-worker cache, README badges, banner, backend agent).

## [1.1.1] - 2026-12-22
### Changed
- **ROADMAP.md items 101–200 aligned exactly** with the requested list (10 groups: smart features, network quality, protocols & resilience, business, user experience, developer, reliability & backup, privacy, service integrations, future), each with an honest status. Recounted across all 200: ✅ 22 done · 🟡 74 partial/local/template · 🖥️ 39 needs backend/VPS · 📅 65 planned.
- Version 1.1.1 (panel footer, service-worker cache, README badges, banner, backend agent).

## [1.1.0] - 2026-12-22
### Added
- **VPS connection (headline):** Python-stdlib backend agent in `backend/` (token auth from env, localhost bind, rate limiting, audit log, CORS allowlist) with `/api/health`, `/api/status`, `/api/peers` (list/add/remove, traffic counters); panel **VPS tab** (agent URL + token in browser only, test connection, live status, fetch peers, push panel user to VPS, clear error handling incl. mixed-content warning); `examples/install-agent.sh` (refuses overwrite, random token printed once), systemd unit template, and `docs/vps-connection.md` (English + Persian summary, HTTPS reverse-proxy guide, security checklist). Agent tested locally: health, 401 without/with wrong token, status, peers, add/remove peer, CORS preflight.
- **ROADMAP.md** with all **200 requested features** and honest status: ✅ 70 done · 🟡 50 partial/local/template · 🖥️ 30 needs backend/VPS · 📅 50 planned. Linked from README (EN/FA) and panel help.
- Panel batch from the 200: bulk user creation, CSV import/export of users, plans + discount-code fields, device/speed-limit fields, gaming & night-download presets, subscription-link generator, all-server config bundle export, global search (Ctrl+K), more shortcuts (1–8, n, v), theme colors, custom logo emoji, Turkish + French UI (core strings, 8 languages total).
- Templates: AmneziaWG, Hysteria2 (server/client), TUIC, Trojan examples (placeholders only); public status-page and download-page templates in `templates/`.

### Changed
- Version 1.1.0 (panel footer, service-worker cache, README badges, banner).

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
