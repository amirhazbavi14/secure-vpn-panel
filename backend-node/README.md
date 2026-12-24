# Secure VPN Panel — VPS backend agent (Node.js edition)

A tiny **Node.js 18+ agent with zero dependencies** (only `node:` builtins —
there is nothing to `npm install`) that runs on your VPS next to WireGuard
and lets the Secure VPN Panel talk to your server: live status, peer list
with traffic counters, add/remove peers, and recent audit logs.

This is the Node.js edition of [`../backend/agent.py`](../backend/agent.py):
**the same API, the same environment variables, the same security model.**
Use whichever runtime you prefer — Python or Node, the panel can't tell
the difference. Version: **2.0.0**.

Full step-by-step guide: [`../docs/vps-connection.md`](../docs/vps-connection.md)

## Quick start (on the VPS)

```bash
# 1) Get the project
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel/backend-node

# 2) Generate a long random token (keep it secret, never commit it)
export SVP_AGENT_TOKEN="$(openssl rand -hex 32)"
echo "$SVP_AGENT_TOKEN"          # copy it into the panel's VPS tab

# 3) Run the agent (listens on 127.0.0.1:8787 by default)
node agent.js
# or: npm start
```

Check it:

```bash
curl http://127.0.0.1:8787/api/health
curl -H "Authorization: Bearer $SVP_AGENT_TOKEN" http://127.0.0.1:8787/api/status
```

The agent **refuses to start** without `SVP_AGENT_TOKEN`, or if the token
is shorter than 24 characters.

Then put HTTPS in front of it (Caddy/Nginx example in
[`../docs/vps-connection.md`](../docs/vps-connection.md)), open the panel →
VPS tab → enter the agent URL + token → Test.

## 🟢 Online users / UUID / config (v2.3.0)

This agent stores users **on the VPS** (`SVP_ONLINE_STORE` JSON, atomic
writes): server-generated UUIDs, online VLESS/WireGuard/Xray configs,
subscription serving from the store, and live online status
(`/api/online-users`, `/api/online`, `/api/heartbeat`, `/api/uuid`).
Full guide: [`../docs/online-vps.md`](../docs/online-vps.md).

## Configuration (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `SVP_AGENT_TOKEN` | *(required, ≥ 24 chars)* | Long random API token. Never commit it. |
| `SVP_AGENT_HOST` | `127.0.0.1` | Bind address. Keep localhost; use a reverse proxy. |
| `SVP_AGENT_PORT` | `8787` | Listen port. |
| `SVP_WG_IFACE` | `wg0` | WireGuard interface name. |
| `SVP_WG_CONF` | *(empty)* | e.g. `/etc/wireguard/wg0.conf` — persist peer add/remove there. |
| `SVP_CORS_ORIGINS` | *(empty = none)* | Comma-separated panel origins allowed by CORS, e.g. `https://amirhazbavi14.github.io`. |
| `SVP_AUDIT_LOG` | *(stdout only)* | Append-only audit log file path. |
| `SVP_RATE_LIMIT` | `60` | Max requests per minute per IP. |
| `SVP_SUB_TOKENS_JSON` | *(empty)* | Inline subscription token map JSON (see below). |
| `SVP_ONLINE_STORE` | `./svp-online-store.json` | Online-users JSON store on the VPS (keep private). |
| `SVP_PUBLIC_HOST` | `vpn.example.com` | Public host/IP used in generated configs. |
| `SVP_XRAY_SNI` / `SVP_REALITY_PBK` / `SVP_REALITY_SID` | `www.speedtest.net` / — / — | REALITY settings for VLESS links. |
| `SVP_WG_PUBLIC_KEY` / `SVP_WG_PORT` / `SVP_DNS` | — / `51820` / `1.1.1.1` | WireGuard config generation. |
| `SVP_SUB_FILE` | *(empty)* | Path to a subscription token map JSON file. |

Example with persistence and CORS:

```bash
SVP_AGENT_TOKEN="$(openssl rand -hex 32)" \
SVP_WG_CONF=/etc/wireguard/wg0.conf \
SVP_AUDIT_LOG=/var/log/svp-agent.log \
SVP_CORS_ORIGINS=https://amirhazbavi14.github.io \
node agent.js
```

## Run it as a systemd service

`/etc/systemd/system/svp-agent-node.service`:

```ini
[Unit]
Description=Secure VPN Panel agent (Node.js)
After=network-online.target wg-quick@wg0.service
Wants=network-online.target

[Service]
Type=simple
# Put the token in a root-only file, not in the unit itself:
#   echo 'SVP_AGENT_TOKEN=<your-long-random-token>' | sudo tee /etc/svp-agent.env
#   sudo chmod 600 /etc/svp-agent.env
EnvironmentFile=/etc/svp-agent.env
Environment=SVP_AGENT_HOST=127.0.0.1
Environment=SVP_AGENT_PORT=8787
Environment=SVP_WG_IFACE=wg0
Environment=SVP_WG_CONF=/etc/wireguard/wg0.conf
Environment=SVP_AUDIT_LOG=/var/log/svp-agent.log
Environment=SVP_CORS_ORIGINS=https://amirhazbavi14.github.io
ExecStart=/usr/bin/node /opt/secure-vpn-panel/backend-node/agent.js
Restart=on-failure
RestartSec=3
# The agent runs `wg set`, so it needs root (or CAP_NET_ADMIN) on the VPS.
User=root
NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now svp-agent-node
curl http://127.0.0.1:8787/api/health
```

## ⚠️ HTTPS reverse proxy — read this

> **Never expose the agent directly to the internet over plain HTTP.**
> The token travels in a header; over plain HTTP anyone on the path can
> read it and take over your WireGuard peers.

Keep the agent bound to `127.0.0.1` (the default) and publish it only
through an **HTTPS reverse proxy** (Caddy or Nginx with a real
certificate) — see [`../docs/vps-connection.md`](../docs/vps-connection.md)
for copy-paste examples. The panel (served over HTTPS) also cannot call a
plain-HTTP agent from the browser, so HTTPS is required either way.

## API

All `/api/*` endpoints except `/api/health` need the token, sent as
`Authorization: Bearer <token>` or `X-SVP-Token: <token>`.
`/sub/<token>` is public — the unguessable token in the path is the
credential.

| Method | Path | Auth | Description |
|---|---|---|---|
| GET | `/api/health` | public | Liveness check: `{"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}`. Reveals nothing sensitive. |
| GET | `/sub/<token>` | sub token in path | Subscription body; `?format=plain\|clash\|singbox`. Unknown token → `404`. |
| GET | `/api/status` | token | Uptime, load average, WireGuard interface + peers. |
| GET | `/api/peers` | token | Peer list with handshake time and RX/TX byte counters. |
| POST | `/api/peers` | token | Add peer: `{"public_key":"...","allowed_ips":"10.8.0.2/32","name":"Ali"}`. |
| DELETE | `/api/peers/<url-encoded-public-key>` | token | Remove a peer. |
| GET | `/api/logs` | token | Recent audit-log entries (last 200). |
| OPTIONS | any | public | CORS preflight (only answered for allowlisted origins). |

Notes:

- `public_key` must be a 44-character base64 WireGuard key;
  `allowed_ips` must look like a CIDR (e.g. `10.8.0.2/32`). Invalid
  input → `400`. JSON body cap is 64 KB; non-object JSON → `400`.
- Bad/missing token → `401`. More than `SVP_RATE_LIMIT` requests per
  minute from one IP → `429`. Unknown path → `404`.
- When WireGuard/`wg` is unavailable the agent still answers, with
  `"wireguard_available": false` (and `"applied": "wireguard-unavailable"`
  on peer add/remove) — it degrades instead of crashing. If
  `SVP_WG_CONF` is set, peers are still persisted to the config file.

## Subscription links (`/sub/<token>`)

Give each user a link like `https://your-domain/sub/<token>` that their
client (v2rayNG, Clash/Mihomo, sing-box, …) refreshes automatically.
The token map comes from `SVP_SUB_FILE` (a JSON file — preferred) and/or
`SVP_SUB_TOKENS_JSON` (inline JSON, overrides/extends the file). It is
re-read on every fetch, so adding/rotating a token needs no restart:

```json
{
  "REPLACE_WITH_A_LONG_RANDOM_TOKEN": {
    "body": "vless://…#My-VPN\n",
    "bodyClash": "proxies: […]\n",
    "bodySingbox": "{\"outbounds\": […]}\n",
    "upload": 0, "download": 0, "total": 10737418240, "expire": 1893456000,
    "filename": "my-vpn.txt", "title": "My VPN"
  }
}
```

```bash
openssl rand -hex 24   # generate a token like this, one per user
export SVP_SUB_FILE=/etc/svp-subs.json   # chmod 600, never commit it
curl https://your-domain/sub/<token>                 # plain body
curl "https://your-domain/sub/<token>?format=clash"  # bodyClash if set
curl "https://your-domain/sub/<token>?format=singbox"
```

`?format=clash|singbox` serves `bodyClash`/`bodySingbox` when present,
otherwise falls back to `body`. Responses are `text/plain` with
`subscription-userinfo` (upload/download/total bytes, `expire` as a Unix
timestamp; `0` = unlimited/never), `profile-title`, `Content-Disposition`
and `Cache-Control: no-store`. The token is compared in constant time
(`crypto.timingSafeEqual` over SHA-256 digests), fetches are
rate-limited, and the audit log records only
`sub-fetch ok|fail format=…` — never the token. Treat a subscription
link like a password: HTTPS only, rotate the token if it leaks.

## Security notes

- **Never expose the agent directly to the internet over plain HTTP.**
  Keep it on localhost and publish it through an HTTPS reverse proxy
  (Caddy/Nginx) — see `docs/vps-connection.md`.
- The token is compared in constant time (`crypto.timingSafeEqual` over
  SHA-256 digests); requests are rate-limited per IP; peer add/remove and
  failed auth are written to the audit log (file + in-memory ring of 200
  for `/api/logs`).
- `wg` is invoked with `execFile` and an argument array — **no shell** —
  so peer keys/IPs can never become shell commands.
- CORS is an allowlist (`SVP_CORS_ORIGINS`), empty by default; restrict
  it to your panel's origin only.
- The agent can change your WireGuard peers — treat the token like a
  server password, rotate it if it leaks, and keep it out of git.

---

## خلاصه فارسی 🇮🇷

این پوشه نسخه **Node.js** ایجنت سرور Secure VPN Panel است؛ دقیقاً همان
API و همان متغیرهای محیطی نسخه پایتون (`backend/agent.py`) را دارد، ولی
با Node نسخه ۱۸ به بالا و **بدون هیچ وابستگی** اجرا می‌شود — نیازی به
`npm install` نیست.

**شروع سریع روی سرور (VPS):**

```bash
cd secure-vpn-panel/backend-node
export SVP_AGENT_TOKEN="$(openssl rand -hex 32)"   # توکن تصادفی و طولانی
node agent.js                                       # روی 127.0.0.1:8787
curl http://127.0.0.1:8787/api/health
```

- بدون توکن (یا با توکن کوتاه‌تر از ۲۴ کاراکتر) ایجنت اصلاً اجرا نمی‌شود.
- توکن را در تب VPS پنل وارد کنید؛ همه درخواست‌های `/api/*` به‌جز
  `/api/health` به توکن نیاز دارند (`Authorization: Bearer <token>`).
- لینک اشتراک: با `SVP_SUB_FILE` (فایل JSON) یا `SVP_SUB_TOKENS_JSON`
  برای هر کاربر یک توکن تصادفی بسازید تا از
  `https://your-domain/sub/<token>` کانفیگش را بگیرد
  (`?format=clash|singbox` هم پشتیبانی می‌شود). لینک اشتراک مثل رمز
  عبور است؛ فقط HTTPS و هرگز آن را در گیت نگذارید.
- ⚠️ **هرگز ایجنت را مستقیم و با HTTP ساده روی اینترنت باز نکنید.**
  آن را روی `127.0.0.1` نگه دارید و فقط پشت پروکسی HTTPS (مثل Caddy یا
  Nginx) منتشرش کنید؛ راهنمای کامل در `docs/vps-connection.md` است.
- برای اجرای دائمی، نمونه سرویس systemd در بخش انگلیسی بالا آمده است.
- اگر WireGuard روی دستگاه نباشد، ایجنت کرش نمی‌کند و با
  `"wireguard_available": false` جواب می‌دهد.
