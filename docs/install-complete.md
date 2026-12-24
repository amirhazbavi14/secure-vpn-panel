# 📦 Complete installation tutorial (from zero)

Everything in one place: panel, agents, PHP/C#/C++ editions, WireGuard
server, HTTPS, tunnels and clients. English main, Persian step-by-step
summary at the end.

> Honest scope: the panel does not provide a VPN by itself. You need your
> own server/VPS for a real connection. Never publish real private keys or
> tokens.

## 0. Prerequisites

- A Linux VPS (1 GB RAM is enough) with root/sudo — for the real VPN.
- A domain name pointing at the VPS (for HTTPS), e.g. `vpn.example.com`.
- WireGuard app on each client device.
- Optional per edition: Python 3.9+, Node.js 18+, PHP 8+, .NET 8 SDK,
  g++/CMake.

## 1. Web panel (fastest)

- **Online:** open https://amirhazbavi14.github.io/secure-vpn-panel/
- **Local:** download/clone the repo and open `index.html`, or serve it:
  `python3 -m http.server 8000` then open `http://127.0.0.1:8000`.
- Data stays in your browser. Export a JSON backup from Settings regularly.

## 2. WireGuard server on the VPS

Follow [server-setup.md](server-setup.md): install WireGuard, create
`wg0.conf`, enable IP forwarding + NAT, open UDP 51820, start
`wg-quick@wg0`. Or use the reviewed script `examples/install-wireguard.sh`
(read it first) / the Docker Compose example.

## 3. Backend agent — Python edition

```bash
sudo cp backend/agent.py /opt/svp-agent.py
export SVP_AGENT_TOKEN="$(openssl rand -hex 32)"   # save this token!
SVP_WG_CONF=/etc/wireguard/wg0.conf python3 /opt/svp-agent.py
```

Or use `examples/install-agent.sh` (creates a systemd service, generates
the token once, env file chmod 600). Full guide: [vps-connection.md](vps-connection.md).

## 4. Backend agent — Node.js edition

Same API, zero dependencies:

```bash
cd backend-node
export SVP_AGENT_TOKEN="$(openssl rand -hex 32)"
SVP_WG_CONF=/etc/wireguard/wg0.conf node agent.js
```

systemd example and env table: [../backend-node/README.md](../backend-node/README.md).

## 5. HTTPS reverse proxy (required before exposing the agent)

The agent binds `127.0.0.1:8787`. Put Caddy or Nginx in front with a real
certificate and proxy `https://vpn.example.com` → `127.0.0.1:8787`.
Set `SVP_CORS_ORIGINS=https://amirhazbavi14.github.io` so the web panel may
call it. Examples in [vps-connection.md](vps-connection.md). **Never**
expose the agent plain-HTTP to the internet.

## 6. Connect the panel to your VPS

Panel → **🖥️ VPS** tab → agent URL (`https://vpn.example.com`) + token →
**Test Connection**. Then fetch peers, push panel users to the VPS, remove
peers, and watch live status/traffic. Errors land in **Logs & errors**.

## 7. PHP edition (shared hosting)

Upload `php/`, copy `config.example.php` → `config.php`, generate the admin
password hash, protect `data.json`, force HTTPS. Step-by-step:
[../php/README.md](../php/README.md). Note: PHP cannot generate X25519 keys
natively — generate keys with `wg genkey` or the web panel and paste them.

## 8. C# CLI

```bash
cd csharp
dotnet build
export SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=...
dotnet run -- status
dotnet run -- peers
dotnet run -- gen-config --name phone --address 10.8.0.2/32 --server-key <key> --endpoint vpn.example.com:51820
```

Details: [../csharp/README.md](../csharp/README.md).

## 9. C++ helper

```bash
cd cpp && make            # or: cmake -B build && cmake --build build
./svp-tool cidr 10.8.0.2/24
./svp-tool validate-key <44-char-key>
./svp-tool check-config phone.conf
./svp-tool log-view agent.log --level error --tail 20
```

Details: [../cpp/README.md](../cpp/README.md).

## 10. Docker

`examples/docker-compose.yml.example` runs WireGuard in a container; adapt
ports/volumes, then run the agent on the host as above. See
[server-setup.md](server-setup.md).

## 11. Tunnels

Panel → **🚇 Tunnels**: SSH (SOCKS/local/remote), WireGuard site-to-site,
Cloudflare Tunnel, FRP, wstunnel — generated commands + guide:
[tunnels.md](tunnels.md).

## 12. Client apps per OS

Windows, macOS, Linux, Android, iOS, ChromeOS, OpenWrt:
[client-setup.md](client-setup.md). Import the `.conf` or scan the QR code
from the panel's **Config & QR** tab.

## 13. Update

- Panel: hard-refresh the site (service worker cache is versioned).
- Agents: replace `agent.py`/`agent.js`, restart the service, check
  `/api/health` version.
- Every release updates README/CHANGELOG/ROADMAP — see
  [../RELEASE-CHECKLIST.md](../RELEASE-CHECKLIST.md).

## 14. Backup

Panel Settings → Export JSON (contains private keys — store encrypted).
Back up `/etc/wireguard/wg0.conf`, the agent env file, and PHP `data.json`.

## 15. Uninstall

Stop/disable the agent service, remove its files and env/token, remove the
reverse-proxy site, `wg-quick down wg0` and remove WireGuard if you no
longer need it, delete panel local data (Settings → Erase all local data).

## 16. Troubleshooting

| Problem | Fix |
|---|---|
| Panel VPS tab: unreachable | Agent running? HTTPS proxy up? CORS origin set? Mixed content (panel is HTTPS, agent must be HTTPS too)? |
| 401 unauthorized | Token mismatch — re-copy `SVP_AGENT_TOKEN`, no spaces |
| 429 | Rate limited; wait a minute or raise `SVP_RATE_LIMIT` |
| Handshake never completes | UDP 51820 open? Endpoint/port correct? Keys match? See [faq-troubleshooting.md](faq-troubleshooting.md) |
| Domestic sites break | Split tunneling / DNS — [split-tunneling-national-network.md](split-tunneling-national-network.md) |
| PHP login disabled | Set a real `admin_password_hash` in `config.php` |
| Panel data gone | Browser storage cleared — restore your JSON backup |

---

## آموزش نصب کامل — خلاصه قدم‌به‌قدم فارسی

1. **پنل:** سایت آنلاین را باز کن یا `index.html` را محلی اجرا کن؛ داده‌ها در مرورگرت می‌مانند و از تنظیمات بکاپ JSON بگیر.
2. **سرور WireGuard:** روی VPS طبق [server-setup.md](server-setup.md) نصب کن و پورت UDP 51820 را باز کن.
3. **ایجنت Python یا Node.js:** توکن امن بساز (`openssl rand -hex 32`) و ایجنت را با همان توکن اجرا کن؛ اسکریپت نصب و systemd در راهنمای [vps-connection.md](vps-connection.md) هست.
4. **HTTPS:** با Caddy یا Nginx جلوی ایجنت پروکسی HTTPS بگذار؛ ایجنت را هیچ‌وقت بدون HTTPS روی اینترنت نگذار.
5. **اتصال پنل به VPS:** در تب VPS آدرس و توکن را بزن و Test Connection را بزن؛ بعد کاربرها را مستقیم روی سرور بساز.
6. **نسخه PHP:** پوشه `php/` را روی هاست آپلود کن، `config.php` بساز و رمز هش‌شده بگذار.
7. **C# و C++:** با دستورهای بخش ۸ و ۹ بساز و اجرا کن.
8. **کلاینت‌ها:** فایل `.conf` یا QR را در اپ WireGuard هر سیستم‌عامل وارد کن.
9. **تانل:** از تب Tunnels دستور آماده SSH/Cloudflare/FRP بگیر.
10. **مشکل داشتی؟** جدول عیب‌یابی بالا و تب «Logs & errors» پنل را چک کن.

## 🟢 Online users / UUID / config on the VPS (v2.3.0)

After the agent + HTTPS steps above, set the `SVP_ONLINE_STORE`,
`SVP_PUBLIC_HOST`, `SVP_REALITY_PBK/SID` and `SVP_WG_PUBLIC_KEY` env
values, restart the agent, and use the panel's **🟢 Online / VPS Live**
tab: users and UUIDs are created online on your VPS and their
VLESS/WireGuard configs + subscription links are served by the server.
Step-by-step (EN + FA): [online-vps.md](online-vps.md).
