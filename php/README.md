# Secure VPN Panel — PHP Edition (v2.0.0)

A self-contained PHP 8 panel for shared hosting or a VPS: manage VPN
servers and users/clients, and generate WireGuard client `.conf` files
plus the matching server `[Peer]` block. No Composer, no external
libraries, no database server required.

> **Honest limits first:** this panel manages *records* and generates
> config files. It does **not** control a live VPS — from shared hosting
> it cannot add/remove peers, restart WireGuard, count traffic or
> enforce device/expiry limits on your server. You apply the generated
> `[Peer]` block on the server yourself. PHP also cannot generate
> X25519 WireGuard keys natively, so keys are generated externally
> (see below) and pasted in.

## Requirements

- PHP **8.0+** with the standard `json`, `mbstring` and `session`
  extensions (present on virtually all shared hosting).
- A web server: Apache (the bundled `.htaccess` is used) or Nginx
  (add the deny rules below — Nginx ignores `.htaccess`).
- **HTTPS.** The panel warns when it is not served over HTTPS; logins
  and private keys must never travel over plain HTTP.
- One writable folder for the JSON data file (ideally outside the
  web root).

## Install

1. Upload this `php/` folder to your hosting (e.g. as `panel/`).
2. Copy the example config and edit it:

   ```sh
   cp config.example.php config.php
   ```

3. Generate the admin password **hash** (never store the plain
   password) and paste it into `config.php` as `admin_password_hash`:

   ```sh
   php -r "echo password_hash('CHANGE_ME_STRONG_PASSWORD', PASSWORD_DEFAULT), PHP_EOL;"
   ```

   No shell access? Run that one-liner on any machine with PHP, or ask
   your host — do **not** use an online "password hash generator" site
   with your real password. Until a real hash is set, login stays
   disabled on purpose. Also change `admin_username`.
4. Protect the data file. Best: set `data_file` in `config.php` to a
   path **outside the web root**, e.g.
   `/home/youruser/private/secure-vpn-panel-data.json`, and make sure
   the web-server user can write that folder. If the data file stays in
   this folder, keep the bundled `.htaccess` (Apache) or add the Nginx
   rules below. `config.php`, `data.json`, `subs.json` and `*.log` are
   also listed in `.gitignore` — never commit them.
5. Open `index.php` over HTTPS and log in. Add a server, then users.

### Nginx deny rules

Add inside your `server { … }` block (adjust the path if the panel is
in a subfolder), then reload Nginx:

```nginx
location ~* ^/panel/(config\.php|config\.example\.php|data\.json|subs\.json|.*\.log)$ {
    deny all;
    return 404;
}

# Optional clean subscription links: /panel/sub/<token>
location ~ ^/panel/sub/([^/]+)/?$ {
    rewrite ^ /panel/index.php?sub=$1 last;
}
```

Verify afterwards that `https://your-domain/panel/data.json`,
`…/panel/config.php` and `…/panel/subs.json` return 403/404, not file
contents.

## Features

- Session login (`password_verify` against the config hash), logout,
  CSRF token on every POST form, `HttpOnly` + `SameSite=Lax` session
  cookie (`Secure` on HTTPS), session regeneration on login.
- Login rate-limit: session-based attempt counter with an increasing
  delay and a 5-minute lock after 5 failures. (A determined attacker
  can drop cookies, so treat this as a speed bump: strong password +
  HTTPS + host-level rate limiting/fail2ban still matter.)
- Dashboard counts: servers, users, active/disabled, expired,
  expiring within 7 days, recent activity.
- Servers CRUD: name, endpoint host/IP, port, DNS, MTU, server public
  key, AllowedIPs, notes. A server with users cannot be deleted.
- Users/clients CRUD: name, server, expiry date, traffic limit (GB),
  device limit, active/disabled status, client address, client
  public/private + preshared keys, notes; search + status/server
  filters.
- WireGuard config generation: view and download the client `.conf`,
  and copy the server `[Peer]` block. Pasted keys are validated as
  44-character base64; missing keys appear as `REPLACE_WITH_…`
  placeholders with a warning.
- Logs page: panel actions and login attempts (success and failure)
  with time and IP; newest 500 entries kept; clear-logs button.
- Subscription links: `index.php?sub=<token>` (or clean `/sub/<token>`
  with the rewrite below) serve per-user config bodies from
  `subs.json` — no login, `?format=plain|clash|singbox`, with
  `subscription-userinfo` / `profile-title` headers. See below.
- All output escaped with `htmlspecialchars`; security headers
  (CSP, `X-Frame-Options`, `nosniff`, no-store).
- Data in one JSON file (`data.json`, created at runtime,
  `flock`-protected writes, `0600` permissions where possible).
  PDO/SQLite would be the alternative for a larger install, but JSON
  keeps shared-hosting setup to a single writable folder.
- Clean inline CSS, dark-mode toggle (remembered, follows the OS by
  default), English UI with Persian (فارسی) labels and an EN/FA toggle
  (RTL in Persian).

## Generating WireGuard keys

PHP has no native X25519 key generation, so generate keys where
WireGuard tools exist and paste them into the forms:

```sh
# Client key pair
wg genkey | tee client_private.key | wg pubkey > client_public.key
# Server public key (on the server)
wg pubkey < server_private.key
# Optional preshared key
wg genpsk
```

The web edition of Secure VPN Panel can also generate keys in the
browser. Note: a client private key you paste here is stored in the
data file so the `.conf` can be regenerated — another reason to keep
that file outside the web root, backed up, and access-restricted. If
you prefer not to store it, leave it blank and fill
`REPLACE_WITH_CLIENT_PRIVATE_KEY` in the downloaded file by hand.

## Applying a user on the server

1. Open the user → **Config**, download the `.conf` for the client.
2. Paste the shown `[Peer]` block into the server's WireGuard config
   (e.g. `/etc/wireguard/wg0.conf`) and reload, e.g.
   `wg syncconf wg0 <(wg-quick strip wg0)`.
3. When a user expires or is disabled/deleted here, remove its
   `[Peer]` block on the server the same way — the panel cannot do it
   for you.

## Subscription links (`?sub=<token>` / `/sub/<token>`)

Give each user a link their client (v2rayNG, Clash/Mihomo, sing-box, …)
refreshes automatically. No login is needed — the unguessable token in
the URL is the credential (`hash_equals` compared; unknown token →
`404`). Setup:

```sh
cp subs.example.json subs.json   # then edit: real token + real bodies
openssl rand -hex 24             # generate a token like this, per user
chmod 600 subs.json              # never commit it (gitignored)
```

`subs.json` maps token → `{body, bodyClash?, bodySingbox?, upload,
download, total, expire, filename, title?}` (bytes; `expire` is a Unix
timestamp; `0` = unlimited/never). Then:

```text
https://your-domain/panel/index.php?sub=<token>
https://your-domain/panel/index.php?sub=<token>&format=clash
https://your-domain/panel/sub/<token>?format=singbox
```

`?format=clash|singbox` serves `bodyClash`/`bodySingbox` when present,
otherwise falls back to `body`. Responses are `text/plain` with
`subscription-userinfo`, `profile-title`, `Content-Disposition` and
`Cache-Control: no-store`; each fetch is audit-logged to the PHP error
log as `svp sub-fetch ok|fail format=…` — never the token.

Clean `/sub/<token>` links need a rewrite to `index.php`: the bundled
`.htaccess` already has one for Apache; for Nginx use the `location`
block in the deny-rules section above. The `?sub=` form works everywhere
with no rewrite. ⚠️ `subs.json` holds live credentials: the bundled
`.htaccess` denies direct download on Apache — on Nginx you **must**
add the deny rule above (or set the `SVP_SUB_FILE` env var to a path
outside the web root; `SVP_SUB_TOKENS_JSON` inline JSON is also
supported, same as the agents). Verify `…/panel/subs.json` returns
403/404. Treat each link like a password: HTTPS only, rotate the token
if it leaks. Note: this serves the bodies you put in `subs.json`; it
does not create accounts or enforce the traffic/expiry numbers.

## Backups

Back up `config.php`, the data file and `subs.json` (if used) together,
somewhere private. Restoring them restores the panel exactly.

---

## خلاصه فارسی

نسخه PHP پنل Secure VPN (نسخه 2.0.0) برای هاست اشتراکی یا VPS است؛
بدون Composer و کتابخانه خارجی، فقط PHP 8+ و HTTPS لازم دارد.

**نصب:** پوشه `php/` را آپلود کنید، `config.example.php` را با نام
`config.php` کپی کنید، هش رمز عبور را با دستور زیر بسازید و در کانفیگ
بگذارید (رمز خام را هرگز ذخیره نکنید)، و فایل داده را ترجیحاً بیرون از
پوشه عمومی سایت نگه دارید:

```sh
php -r "echo password_hash('رمز-قوی-شما', PASSWORD_DEFAULT), PHP_EOL;"
```

**امکانات:** ورود امن با هش رمز، محافظت CSRF، محدودیت تلاش ورود،
داشبورد، مدیریت کامل سرورها و کاربران (تاریخ انقضا، حجم، تعداد دستگاه،
وضعیت فعال/غیرفعال)، ساخت و دانلود کانفیگ WireGuard و بخش `[Peer]`
سرور، صفحه گزارش‌ها، حالت تاریک و رابط انگلیسی/فارسی. داده‌ها در یک
فایل JSON با قفل `flock` ذخیره می‌شوند.

**محدودیت صادقانه:** این پنل از روی هاست اشتراکی سرور زنده را کنترل
نمی‌کند؛ بخش `[Peer]` را باید خودتان روی سرور اعمال کنید و محدودیت
حجم/دستگاه/انقضا فقط رکورد است، نه اعمال خودکار. PHP هم نمی‌تواند
کلید X25519 بسازد؛ کلیدها را با `wg genkey` یا پنل وب بسازید و اینجا
بچسبانید. برای Nginx حتماً قواعد deny بالا را اضافه کنید، چون
`.htaccess` روی Nginx کار نمی‌کند.
