# Connect the panel to your VPS 🖥️🔐

Since v1.1.0 the panel can talk to a small **backend agent** running on your
VPS: live server status, the real WireGuard peer list with traffic counters,
and pushing a panel user to the server as a peer — no more copy-pasting
`[Peer]` blocks by hand.

> 🇮🇷 خلاصه فارسی در انتهای همین صفحه است.

## How it works

```
[ Panel in your browser ] --HTTPS--> [ Caddy/Nginx on VPS ] --> [ agent 127.0.0.1:8787 ] --> wg (WireGuard)
        token in browser only            TLS + domain              token-authenticated API
```

- The agent is `backend/agent.py` — Python 3 standard library only, no pip.
- It binds to **localhost only** and requires a long random token.
- You publish it through an **HTTPS reverse proxy** on your own domain.
- The panel stores the agent URL + token **only in your browser**
  (localStorage). Treat the token like a server password.

## Step 1 — Install WireGuard + the agent on the VPS

First set up WireGuard itself: [server-setup.md](server-setup.md).
Then install the agent:

```bash
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
sudo bash examples/install-agent.sh
```

The script refuses to overwrite an existing install, generates a random
token, stores it in `/etc/secure-vpn-panel/agent.env` (chmod 600), starts
the `svp-agent` systemd service and **prints the token once — save it**.

Check it locally on the VPS:

```bash
curl http://127.0.0.1:8787/api/health
curl -H "Authorization: Bearer YOUR_TOKEN" http://127.0.0.1:8787/api/status
```

## Step 2 — Put HTTPS in front (required)

Browsers block an HTTPS panel page from calling a plain-HTTP agent
(mixed content), and your token must never travel unencrypted.

**Caddy** (automatic HTTPS) — point a subdomain like `agent.example.com`
at the VPS, then:

```caddyfile
agent.example.com {
    reverse_proxy 127.0.0.1:8787
}
```

**Nginx** sketch:

```nginx
server {
    listen 443 ssl;
    server_name agent.example.com;
    # ssl_certificate ... (use certbot)
    location / {
        proxy_pass http://127.0.0.1:8787;
        proxy_set_header Authorization $http_authorization;
    }
}
```

Then allow your panel origin in `/etc/secure-vpn-panel/agent.env`:

```ini
SVP_CORS_ORIGINS=https://amirhazbavi14.github.io
```

and restart: `sudo systemctl restart svp-agent`.

## Step 3 — Connect from the panel

1. Open the panel → **VPS** tab.
2. Enter the agent URL (`https://agent.example.com`) and the token.
3. Click **Test connection**. You should see live status: uptime, load,
   WireGuard interface and peer count.
4. **Fetch peers** shows the server's real peers with RX/TX counters.
5. Pick a panel user and click **Push user to VPS** — the agent adds them
   as a live WireGuard peer and persists them into `wg0.conf`
   (when `SVP_WG_CONF` is set, which the installer does).

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| "Failed to fetch" / unreachable | Agent down (`systemctl status svp-agent`), wrong URL, DNS/firewall, or CORS origin not allowed in `SVP_CORS_ORIGINS`. |
| 401 unauthorized | Wrong/old token. Compare with `/etc/secure-vpn-panel/agent.env`; rotate by editing it and restarting the service. |
| Mixed-content warning | Panel is HTTPS but agent URL is `http://`. Use the HTTPS proxy URL. |
| `wireguard_available: false` | `wg` not installed or interface `wg0` not up (`wg show`). Set `SVP_WG_IFACE` if yours differs. |
| Peer added but gone after reboot | `SVP_WG_CONF` not set/writable, so it was live-only. Check the env file. |
| 429 | Rate limit hit (default 60 req/min/IP). Wait a minute or raise `SVP_RATE_LIMIT`. |

## Security checklist ✅

- [ ] Agent bound to `127.0.0.1` only; firewall does **not** open 8787.
- [ ] HTTPS reverse proxy with a real certificate; no plain HTTP exposure.
- [ ] Long random token, stored chmod 600, never committed to git or shared.
- [ ] `SVP_CORS_ORIGINS` contains only your panel's origin.
- [ ] Audit log enabled (`SVP_AUDIT_LOG`) and checked occasionally.
- [ ] Panel itself deployed behind authentication; browser profile trusted.
- [ ] Token rotated immediately if it ever leaks.

---

## 🇮🇷 خلاصه فارسی — اتصال پنل به VPS

از نسخه 1.1.0 پنل می‌تواند به یک **ایجنت بک‌اند** روی VPS تو وصل شود:
وضعیت زنده سرور، لیست واقعی Peerهای WireGuard با حجم مصرف، و فرستادن
کاربر پنل به سرور بدون کپی دستی.

1. روی VPS اول WireGuard را نصب کن ([راهنمای سرور](server-setup.md))، بعد:
   `git clone https://github.com/amirhazbavi14/secure-vpn-panel.git` و
   `sudo bash examples/install-agent.sh` — اسکریپت یک توکن تصادفی می‌سازد
   و فقط یک بار نشانش می‌دهد؛ ذخیره‌اش کن.
2. حتماً جلوی ایجنت **HTTPS** بگذار (مثلاً با Caddy روی یک ساب‌دامین)؛
   ایجنت را هیچ‌وقت مستقیم و بدون رمزنگاری روی اینترنت باز نکن.
   در فایل `/etc/secure-vpn-panel/agent.env` مقدار `SVP_CORS_ORIGINS`
   را برابر آدرس پنل بگذار و سرویس را ری‌استارت کن.
3. در پنل وارد تب **VPS** شو، آدرس ایجنت و توکن را وارد کن و
   **Test connection** را بزن. توکن فقط در مرورگر خودت ذخیره می‌شود؛
   مثل رمز سرور از آن محافظت کن و اگر لو رفت عوضش کن.
