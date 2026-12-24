# ☁️ Cloudflare Worker — 50 users, 90 days, VLESS default (v2.4.0)

## English
Build a free Cloudflare Worker that serves **50 user configs**: each user gets a UUID, a subscription token, a **90-day expiry** enforced by the Worker date check, and an **unlimited-traffic label** (the Worker does not meter traffic). Default protocol everywhere: **VLESS** (WS+TLS on the Worker, REALITY+SNI `www.speedtest.net` on your VPS).

### Exact steps (GUI, easiest)
1. Cloudflare dashboard → My Profile → API Tokens → Create Token → template **Edit Cloudflare Workers** (needs Workers Scripts Edit + Account read). Copy the token — never share it, never commit it.
2. Copy your **Account ID** (Workers & Pages page, right sidebar).
3. Open Secure VPN Panel GUI → **☁️ کلادفلر ۵۰ کاربر** tab → paste token + Account ID → worker name `svp-50users` → location remark → **Build Worker + 50 users**.
4. The GUI uploads the Worker via the Cloudflare API (token stays in memory only, never saved/logged), enables the workers.dev subdomain, and prints 50 VLESS links + `/sub/<token>` links. Copy/export JSON and give each user one link.
5. Test: `https://svp-50users.<your-subdomain>.workers.dev/health`

### Manual / wrangler
Deploy `cloudflare/worker-50users.js` with env `USERS_JSON` (array of name/uuid/token/expires/location) and optional `ORIGIN` = your VPS Xray WS inbound, `WORKER_HOST`.

### Endpoints
- `GET /health` · `GET /sub/<token>` (base64 subscription) · `GET /config/<uuid>` (JSON + VLESS link)

### Honest limits
Cloudflare free plan has daily request limits and its own ToS; it can rate-limit or remove Workers. "Unlimited 90-day" means config validity + no traffic cap in this Worker — **not** a guarantee the service stays up 90 days or bypasses filtering. A bare Worker is not a VPN exit: real traffic needs your VPS/origin behind it (ORIGIN). Revoke a user by rebuilding with a new list (GUI) — old tokens stop working.

## فارسی
در پنل گرافیکی تب «کلادفلر ۵۰ کاربر»: توکن API کلادفلر (قالب Edit Cloudflare Workers) و Account ID را وارد کن و دکمه ساخت را بزن؛ Worker ساخته می‌شود و ۵۰ کانفیگ VLESS با اعتبار ۹۰ روزه و برچسب نامحدود می‌گیری. توکن فقط در حافظه می‌ماند و ذخیره نمی‌شود. محدودیت صادقانه: پلن رایگان کلادفلر سقف درخواست روزانه و قوانین خودش را دارد و خروجی واقعی به VPS تو نیاز دارد؛ تضمین دور زدن فیلترینگ نیست.
