# 🩻 Xray — VLESS + REALITY (and VMess / Trojan / Shadowsocks)

Xray-core support in Secure VPN Panel: install Xray on **your own VPS**,
generate client links / subscriptions in the panel's **Xray** tab, and import
them into a client app.

> **Honest scope:** the panel and these templates do not provide a VPN by
> themselves. You need your own VPS (outside the filtered network) with a
> public IP, and you run Xray on it. REALITY makes your traffic look like a
> real TLS connection to a real site, which helps against filtering, but
> **no setup can guarantee it is never blocked** — IPs, SNIs and protocols
> can be blocked at any time. Keep a second protocol/port ready.

## 🇮🇷 خلاصه فارسی

- **Xray** یک هسته‌ی پروکسی است؛ **VLESS** پروتکل سبک آن و **REALITY**
  روشی است که اتصال شما را شبیه اتصال TLS واقعی به یک سایت واقعی
  (پیش‌فرض این پروژه: `www.speedtest.net`) نشان می‌دهد و نیازی به دامنه و
  گواهی SSL خودتان ندارد.
- برای استفاده، یک **VPS شخصی** خارج از شبکه‌ی فیلترشده لازم است؛ پنل به
  تنهایی VPN نمی‌دهد و هیچ روشی تضمینِ عبور همیشگی از فیلترینگ ندارد.
- نصب سریع روی VPS (لینوکس + systemd، با کاربر root):
  `sudo bash examples/install-xray.sh` — اسکریپت روی کانفیگ موجود
  بازنویسی نمی‌کند، کلیدها را روی خود سرور می‌سازد و لینک کلاینت را چاپ
  می‌کند. کلید خصوصی (privateKey) فقط روی سرور می‌ماند و هرگز نباید
  منتشر شود؛ در کلاینت فقط کلید عمومی (`pbk`) قرار می‌گیرد.
- پورت `443/tcp` را در فایروال باز کنید: `ufw allow 443/tcp` (و در پنل
  شرکت ارائه‌دهنده‌ی VPS هم بررسی کنید).
- SNI باید یک سایت واقعی با TLS 1.3 و HTTP/2 باشد و `dest` دقیقاً
  `همان‌دامنه:443` باشد. اگر SNI مسدود شد، یک SNI دیگر امتحان کنید.
- در تب **Xray** پنل، آدرس سرور، UUID، کلید عمومی، shortId و SNI را وارد
  کنید تا لینک `vless://` و اشتراک (subscription) ساخته شود؛ بعد آن را در
  برنامه‌هایی مثل v2rayNG یا Hiddify (اندروید)، Streisand (آیفون)،
  Nekoray یا v2rayN (ویندوز) وارد کنید.
- خطاهای رایج: ساعت سرور/گوشی همگام نیست، پورت 443 بسته است، کلید
  عمومی/خصوصی یا shortId اشتباه است، یا SNI انتخابی مسدود شده است.
  جزئیات و راه‌حل‌ها در بخش Troubleshooting پایین (انگلیسی) آمده است.

## What is Xray / VLESS / REALITY?

- **Xray-core** ([XTLS/Xray-core](https://github.com/XTLS/Xray-core)) is a
  proxy core (a V2Ray fork) speaking VLESS, VMess, Trojan, Shadowsocks and
  more, with flexible routing.
- **VLESS** is its lightweight protocol: no built-in encryption of its own,
  it relies on the transport security (TLS or REALITY) and authenticates
  clients by UUID. With `flow: xtls-rprx-vision` it avoids double TLS
  encryption ("Vision" flow) — client and server flow must match.
- **REALITY** replaces the TLS certificate: instead of your own domain +
  cert, the server borrows the TLS handshake of a real site (`dest`). To a
  network observer (and to active probers) it looks like that site; only
  clients holding the matching **public key** (`pbk`), **shortId** (`sid`)
  and an allowed **SNI** get proxied. The **private key** never leaves the
  server.
- **VMess-WS** (VMess over WebSocket, usually behind a CDN/reverse proxy),
  **Trojan** (TLS with your own domain/cert) and **Shadowsocks** are also in
  the example config as fallbacks — you do not need all of them.

## Install (script, recommended)

On your Linux VPS (Debian/Ubuntu-style, systemd), as root:

```sh
git clone https://github.com/amirhazbavi14/secure-vpn-panel.git
cd secure-vpn-panel
sudo bash examples/install-xray.sh
```

[`examples/install-xray.sh`](../examples/install-xray.sh):

1. Checks root + systemd, and **refuses to overwrite** an existing
   `/usr/local/etc/xray/config.json` (back it up and remove it yourself for
   a fresh install).
2. Installs Xray-core with the official
   [XTLS/Xray-install](https://github.com/XTLS/Xray-install) script.
3. Generates REALITY x25519 keys, a shortId and a client UUID **on the
   server only** — no real secret is ever stored in this repository.
4. Writes a VLESS-REALITY config (`dest`/`serverNames` =
   `www.speedtest.net:443` by default; override with `SNI_HOST=…`,
   `XRAY_PORT=…`), validates it with `xray run -test`, opens `443/tcp` in
   ufw if ufw is active, and enables the `xray` systemd service.
5. Prints a client-link template — replace `YOUR_VPS_IP_OR_DOMAIN` with
   your server address, then import it (or paste the values into the
   panel's Xray tab).

## Install (manual)

```sh
# 1. Official installer (installs /usr/local/bin/xray + xray.service)
bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install

# 2. Generate your values
xray x25519     # REALITY key pair (newer builds label the public key "Password")
xray uuid       # one client UUID per user/device
openssl rand -hex 8   # shortId (even-length hex, up to 16 chars)

# 3. Start from the full example and replace every REPLACE_WITH_…
#    templates/xray-config.example.json  ->  /usr/local/etc/xray/config.json
#    (delete inbounds you do not use; chmod 600 the file)

# 4. Validate, open the firewall, start
xray run -test -config /usr/local/etc/xray/config.json
ufw allow 443/tcp        # + your cloud provider's security group
systemctl enable --now xray
systemctl status xray    # logs: journalctl -u xray -f
```

[`templates/xray-config.example.json`](../templates/xray-config.example.json)
is a complete placeholder-only server config: optional API/stats/policy,
**VLESS-REALITY `443`**, **VMess-WS `10001`** (loopback — put it behind
your HTTPS reverse proxy), **Trojan `8443`** (needs your cert files),
**Shadowsocks `8388`** (2022-blake3; password = `openssl rand -base64 32`),
`freedom`/`blackhole`/`dns` outbounds, and routing that blocks private IPs
and (placeholder) `geosite:category-ads-all` ads. Delete what you don't use
and close those ports.

## SNI guidance (REALITY `dest` / `serverNames`)

- Default in this project (owner's choice): **`www.speedtest.net`**, so
  `dest: "www.speedtest.net:443"` and `serverNames: ["www.speedtest.net"]`,
  and clients send `sni=www.speedtest.net`.
- The SNI host must be a **real site supporting TLS 1.3 and HTTP/2 (h2)**,
  reachable from your VPS on port 443, ideally not a site you own and not
  one whose IP is your VPS. `dest` must be exactly `<sni-host>:443` and
  `serverNames` must contain the SNI clients send — a mismatch fails the
  handshake.
- Test a candidate from the VPS before using it:

  ```sh
  openssl s_client -connect www.speedtest.net:443 -servername www.speedtest.net -alpn h2 </dev/null
  # want: Protocol TLSv1.3 (or "New, TLSv1.3") and ALPN protocol: h2
  curl -sI --http2 https://www.speedtest.net | head -n 1
  ```

- Alternatives if the default SNI is blocked/slow on your network (test each
  the same way; availability varies by country/ISP): other large TLS 1.3/h2
  sites, e.g. `www.microsoft.com`, `www.apple.com`, `dl.google.com`,
  `www.amazon.com`, `addons.mozilla.org`. Changing SNI means changing
  `dest` + `serverNames` on the server **and** `sni=` in every client link,
  then `systemctl restart xray`.
- Avoid SNIs that are themselves blocked where your users are, sites behind
  the same CDN IP range as your VPS, and anything you control (it links the
  server to you).

## Using the panel's Xray tab

1. Install Xray as above and note the printed UUID, **public key**, shortId
   and SNI (never the private key — it stays in the server config).
2. Open the panel's **Xray** tab and fill in: server address (IP or domain),
   port (`443`), UUID, public key (`pbk`), shortId (`sid`), SNI
   (`www.speedtest.net`), flow (`xtls-rprx-vision`), fingerprint (`chrome`).
3. Generate the `vless://…` link (and QR code) and/or a subscription, and
   import it into a client app. Everything is generated in your browser;
   the panel does not send your keys anywhere.
4. For several users, generate one UUID per user in the server config
   `clients` list so you can revoke a single user without touching others.

A client link looks like (placeholders only):

```text
vless://REPLACE_WITH_UUID@YOUR_VPS_IP_OR_DOMAIN:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=www.speedtest.net&fp=chrome&pbk=REPLACE_WITH_PUBLIC_KEY&sid=REPLACE_WITH_SHORT_ID&type=tcp#SecureVPNPanel-Xray
```

## Client apps

| Platform | Apps (import the `vless://` link or subscription URL) |
|---|---|
| Android | **v2rayNG**, **Hiddify** |
| iOS | **Streisand**, Hiddify, Shadowrocket (paid) |
| Windows | **v2rayN**, **Nekoray**, Hiddify |
| macOS / Linux | **Nekoray**, Hiddify, v2rayN (Linux builds) |

Keep clients updated — REALITY/Vision support and fingerprinting improve
often. In the client, the fields must match the server exactly: UUID, flow,
`security=reality`, SNI, `pbk`, `sid`, port.

## Subscription formats

- **Plain / base64 link list** — one `vless://` / `vmess://` / `trojan://` /
  `ss://` link per line, usually base64-encoded as a whole. Works in
  v2rayNG, Streisand, Nekoray, v2rayN.
- **Clash / Mihomo YAML** — for Clash-family clients (Hiddify can import
  these too).
- **sing-box JSON** — for sing-box / Hiddify-style clients.
- The panel can generate these, and the VPS agent can serve them from
  `/sub/<token>` (`?format=plain|clash|singbox`, see `docs/api.md`). Treat a
  subscription URL like a password: anyone with it has your keys — serve it
  over HTTPS only and rotate the token if it leaks.

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| Works for nobody, `xray` not running | `systemctl status xray`, `journalctl -u xray -n 50`. Config typo → `xray run -test -config /usr/local/etc/xray/config.json`. Port 443 already used by nginx/Caddy → stop it or move Xray. |
| Timeout connecting | Firewall: `ufw allow 443/tcp` **and** the cloud security group; check the VPS IP/domain in the link; confirm something listens: `ss -ltnp \| grep :443`. |
| Connects, then immediately drops / TLS errors | REALITY mismatch: client `pbk` must be the public half of the server `privateKey`, `sid` must be one of `shortIds`, SNI must be in `serverNames`, flow must match (`xtls-rprx-vision` both sides). Regenerate with `xray x25519` if unsure — and update every client. |
| Handshake fails after a while / only on one ISP | SNI blocked or `dest` unreachable from the VPS. Test with the `openssl s_client` command above; switch SNI (server + clients) per the guidance section. |
| VMess/Trojan/SS work, REALITY doesn't (or vice versa) | They are independent inbounds — check that inbound's port, keys and client fields separately. |
| Everything fails, clocks look wrong | **Time sync:** REALITY/TLS are time-sensitive. Enable NTP on server and phone: `timedatectl set-ntp true`, check `date -u`. |
| Slow / unstable | Try another SNI/dest closer to the VPS, check VPS bandwidth/CPU, avoid double-proxying, update Xray + client. |
| `geosite:category-ads-all` config error | Your geo files lack that list — update `geoip.dat`/`geosite.dat` (official installer does) or delete the ads routing rule. |

## Security notes

- `privateKey`, Trojan/SS passwords and subscription tokens are secrets:
  server config `chmod 600`, never commit them, never paste them into chats.
  Clients only ever get the REALITY **public** key.
- One UUID per user/device; revoke by removing that client and restarting.
- Keep Xray updated (re-run the official installer), keep the VPS patched,
  and use SSH keys. The agent's `/api/status` reports
  `xray: {installed, running}` so the panel can show whether Xray is up.
