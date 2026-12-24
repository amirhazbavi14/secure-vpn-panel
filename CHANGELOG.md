# Changelog

All notable changes to Secure VPN Panel. Updates ship weekly.

## [2.5.1] - 2026-12-25
### Fixed
- Windows `python312.dll was not found` popup: install.ps1 now finds the real Python via the `py` launcher, verifies `import tkinter` and the DLL next to python.exe, repairs broken Python with `winget install Python.Python.3.12 --force`, refreshes PATH, and pins Desktop/Start shortcuts to the verified `pythonw.exe` absolute path instead of a bare PATH/Store-stub pythonw. Clear manual-fix guidance printed on failure. Still pure ASCII, no BOM, no block comment.
- Offline AI log doctor: new python312.dll pattern with Persian fix steps (panel.py + panel-cli.js).
### Added
- Language Manager (program languages ONLY, not the 40 examples): GUI Languages tab + `python panel.py languages [install [all]]` / `node panel-cli.js languages` - detects installed/missing Python, Node.js, Git (core, auto-downloaded by installer) and PHP, C#/.NET, C++ compiler editions; Windows winget install, brew/apt/pkg guidance elsewhere.
- `docs/install-all-os.md` (EN + FA): install tutorials for Windows, macOS, Ubuntu/Debian, Fedora, Arch, Android Termux (CLI), iOS note, ChromeOS, Docker.
- `install-vps.sh`: one-command VPS installer (Ubuntu/Debian) - Python3+Node+Git, panel in /opt/secure-vpn-panel, svp-agent systemd service with token printed once (env chmod 600), svp-panel CLI, daily auto-update timer, optional SVP_WITH_XRAY=1; idempotent, keeps existing token/settings.
- README EN/FA v2.5.1 section with Windows rerun command, all-OS tutorial link and VPS one-liner; badges 2.5.1.
### Honest limits
- Installer logic verified by byte/syntax checks in Linux env, not on real Windows; VPS script bash -n checked, not run on a real VPS here. Agent must stay behind HTTPS; real VPN still needs your own VPS.

## [2.5.0] - 2026-12-24
### Added
- Python-first graphical desktop app `panel.py` (Tkinter, stdlib only, no pip): Dashboard, Users, Servers, VLESS (default, SNI www.speedtest.net), WireGuard, Subscription, Sales, VPS Online, Cloudflare 50-users/90-day builder, NetworkHome instant tunnel, 35 tunnel models, national-net split, 51 locations, real Terminal tab, Logs, Help, auto-update check.
- Offline AI log doctor (no API key, no cloud): GUI tab "AI رفع لاگ" + `python panel.py ai-log` + `node panel-cli.js ai-log`; pattern-matches PowerShell/BOM, Git/winget, Python/Node missing, port-in-use, VPS 401/timeout/CORS, Cloudflare token, Xray, DNS, TLS, permission and JSON errors; Persian cause + exact fix steps. Rule-based local engine, not a cloud LLM.
- Node.js CLI `panel-cli.js` (zero deps) mirroring all commands; Python CLI mode in panel.py.
- `install.py` bootstrap alternative.
### Fixed
- install.ps1 rewritten minimal/bulletproof: pure ASCII, no BOM, no block comment (root cause of the irm|iex ParserError), line comments only; installs Git/Python/Node via winget, Desktop+Start shortcut to `pythonw panel.py`, daily auto-update task.
- Legacy PowerShell GUI/terminal (panel-gui.ps1/panel.ps1) clearly marked LEGACY; main path is Python + Node.
- Removed empty live-site link left after website deletion; version badges 2.5.0; DNS 1.1.1.1 untouched.
### Honest limits
- Tkinter GUI not display-tested in the Linux build env (compile + CLI/logic tested live); Cloudflare free limits/ToS and VPS-origin requirement unchanged.

## [2.4.0] - 2026-12-24
### Added
- Graphical complete edition: Cloudflare tab (API token in memory only) builds a Worker via Cloudflare API with 50 users, 90-day expiry, unlimited-traffic label, VLESS default; copy/export/revoke-by-rebuild.
- NetworkHome instant tunnel (auto best model, VLESS+REALITY SNI www.speedtest.net), home LAN profile, national-network split, Xray proxy run/stop.
- 35 tunnel models catalog with auto-select; national-net rules in GUI/web/terminal.
- Complete 51-location picker in GUI; VPS pull-all (health/status/online/users).
- Terminal install/update: `panel.ps1 install|update|self-update`, `cf-50`, `networkhome`, `tunnels35`, `national`, `proxy`.
- Auto-update: GUI/terminal GitHub version check + git pull; installer creates daily Task Scheduler auto-update (no admin).
- `cloudflare/worker-50users.js`; features live in GUI/terminal/agents (website removed); long README EN/FA; docs/cloudflare-worker-50users.md + docs/networkhome.md.
### Removed
- GitHub Pages website deleted at owner request: index.html, web assets, PWA, robots/sitemap removed; only the program (GUI/terminal/agents/Cloudflare worker) remains. Disable Pages in repo Settings > Pages > Source: None if still enabled.
### Honest limits
- Cloudflare free limits/ToS apply; bare Worker is not a VPN exit (needs VPS ORIGIN); no guaranteed bypass.

## [2.4.0] - 2026-12-24 — Online / VPS Live: server UUID + online config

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
  fresh panel preview (v2.4.0), README EN/FA + badges refreshed.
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
