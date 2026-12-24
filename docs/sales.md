# Selling with Secure VPN Panel — فروش با پنل

> **Honest scope up front / شفاف از اول:** the panel + these templates help you
> *organize* selling (plans, orders, coupons, resellers, trials, renewals,
> revenue view). They do **not** by themselves take money, verify payment, or
> create/activate a VPN account on a server. Automatic payment verification and
> automatic activation need a **backend on your own VPS** (with the agent)
> connected to a payment gateway. Until that exists, activation is **manual**:
> customer pays → sends receipt → you create/extend the user → you send the
> subscription link.
>
> پنل و این قالب‌ها فروش رو *مرتب* می‌کنن، ولی خودشون پول نمی‌گیرن، پرداخت رو
> تأیید نمی‌کنن و روی سرور اکانت نمی‌سازن. پرداخت و فعال‌سازی خودکار نیاز به
> **بک‌اند روی VPS خودت** + درگاه پرداخت داره. تا اون موقع فعال‌سازی **دستی**ه:
> مشتری پرداخت می‌کنه ← رسید می‌فرسته ← تو کاربر رو می‌سازی/تمدید می‌کنی ← لینک ساب رو می‌فرستی.

---

## 1. What you get / چی داری

| Piece | File | Real or template? |
|---|---|---|
| Pricing / storefront page | `templates/storefront.html` | Template — edit `PLANS` + admin link, host anywhere static |
| Customer self-service page | `templates/customer.html` | Template — **demo data** until wired to a backend endpoint |
| Plans / orders / coupons / resellers / trials / renewal / revenue | Panel sales tabs (`index.html`) | Local panel data (browser storage) — your sales bookkeeping |
| Payment + auto-activation | — | **Needs your backend + gateway** (guide below) |

## 2. Sales workflow (manual, works today) / روند فروش دستی (همین امروز کار می‌کنه)

1. **Plans (پلن‌ها):** define plans in the panel (name, days, traffic GB, device
   limit, price). Keep the same list in `templates/storefront.html` (`PLANS`
   array at the top of the script) so the public page matches.
2. **Storefront (ویترین):** publish `storefront.html` (GitHub Pages / your
   domain / Cloudflare Pages). Replace `https://t.me/REPLACE_WITH_ADMIN` with
   your real admin/support contact and set your real prices — the shipped
   prices are placeholders.
3. **Order (سفارش):** customer messages the admin with the plan name. Record
   the order in the panel (customer, plan, amount, status: pending → paid →
   delivered) so nothing is lost in chat history.
4. **Payment (پرداخت):** card-to-card / crypto / gateway link (see §4). Ask
   for the receipt screenshot + transaction id.
5. **Activation (فعال‌سازی دستی):** after you verify the money arrived, create
   the user on your server/panel (Xray inbound, traffic + expiry + device
   limit), then send the subscription link. Mark the order delivered.
6. **Customer page (صفحه مشتری):** send `customer.html` so customers can see
   usage/expiry and copy their sub link — but note it shows **demo data**
   until your backend endpoint exists (§5). Don't present demo numbers as real.
7. **Renewal (تمدید):** customer requests renewal (Telegram/email button on
   the customer page), pays, you extend expiry/traffic on the same account so
   their link keeps working. Track renewals as new orders.
8. **Trials (تست):** offer a short trial plan (e.g. 1 day / 1 GB / 1 device).
   Create trial users with tight limits and short expiry; convert manually.
9. **Coupons (کد تخفیف):** create coupon codes in the panel (percent or fixed
   amount, expiry, max uses). Apply them when quoting the price in chat;
   a static page cannot enforce a coupon — enforcement happens when you (or
   your backend) confirm the paid amount.
10. **Resellers (نماینده‌ها):** give each reseller their own price list /
    discount tier and record their orders separately in the panel. Settle
    balances manually (or via your backend later). Never share your main
    server admin credentials with resellers — give them only the users/links
    they sold.
11. **Revenue dashboard (داشبورد درآمد):** the panel's revenue view sums your
    recorded orders (today / month / per plan / per reseller). It is only as
    accurate as the orders you record — it does not read your bank/gateway.

## 3. Templates usage / استفاده از قالب‌ها

### `templates/storefront.html`
- Standalone single file, inline CSS/JS, **no external CDN/fonts/images**;
  FA/EN toggle with RTL for Persian, dark-mode friendly.
- Edit the `PLANS` array (names FA/EN, days, `priceToman`, `priceUsd`,
  features) and `CONFIG.adminUrl` / `CONFIG.paymentUrl` at the top of the
  `<script>`. Prices are display-only placeholders.
- The "pay online" button points at `PAYMENT_PLACEHOLDER` — replace it only
  with a real payment link whose callback your backend verifies (§4).
  A payment link without verification = anyone can claim they paid.

### `templates/customer.html`
- Standalone single file, FA/EN, usage bar, expiry countdown, copyable
  subscription link, renewal buttons (Telegram placeholder + `mailto:`
  placeholder — replace both).
- **Demo data is clearly marked in the UI.** Any token shows the same demo
  account. For real data, implement the endpoint described in the file's top
  comment, e.g. `GET https://YOUR_DOMAIN/api/customer?token=…` returning
  plan/used/total/expiry/subUrl JSON, then replace `loadDemo`-style filling
  with a `fetch()`. Only ever expose the customer's own token — never admin
  credentials or server secrets in a public page.

## 4. Payment gateways — honest guide / درگاه‌های پرداخت

**Golden rule:** never activate on the customer's word or on a browser
redirect alone. Activation must happen only after your **backend** verifies
the payment server-to-server (callback + verify call / webhook signature).
A static page (GitHub Pages etc.) cannot do this — you need a backend
(Node/PHP/… on your VPS, behind HTTPS) holding the gateway secrets.

### ZarinPal (زرین‌پال) — for Iranian customers
- Register at ZarinPal, get a **Merchant ID** (placeholder format:
  `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` — **never commit your real one**).
- Flow your backend must implement: create payment request (amount, callback
  URL, description) → redirect customer to the gateway → on callback, call
  ZarinPal's **verify** endpoint from the backend with the authority code and
  amount → only if verify succeeds, mark the order paid and activate/extend
  the user. Store the `ref_id` on the order.
- Amounts are in Toman/Rial per ZarinPal's API — double-check the unit in
  their current docs before going live, and test with small amounts first.
- Keep the Merchant ID in backend environment variables, not in HTML/JS.

### Stripe — for international cards
- Create a Stripe account, use **Checkout / Payment Links** for the simplest
  start, or Checkout Sessions from your backend for per-order amounts.
- Verify payment via **webhooks** (`checkout.session.completed`) with the
  webhook signing secret checked on your backend — not via the success URL.
- Keys: publishable key may be public; **secret key and webhook secret stay
  on the backend only** (placeholders: `sk_live_REPLACE_ME`,
  `whsec_REPLACE_ME` — never commit real keys).
- Note availability/sanctions limits for your country and your customers
  before relying on Stripe.

### Crypto / manual card-to-card (کارت‌به‌کارت / کریپتو)
- Simplest start, fully manual: customer transfers, sends receipt/tx-hash,
  you verify in your banking app / block explorer, then activate.
- Watch for fake receipt screenshots: always confirm the money/tx actually
  arrived, amount matches the plan (minus coupon), and the tx-hash hasn't
  been reused for another order. Record the tx id / tracking code per order.
- Crypto prices move — quote the exact coin amount and a short validity
  window, or price in USD/Toman and convert at payment time.

## 5. What a real backend adds / بک‌اند واقعی چی اضافه می‌کنه

- Payment callback/webhook verification → **automatic activation & renewal**.
- Customer endpoint for real usage/expiry on `customer.html`.
- Coupon enforcement, reseller balances, order database (instead of browser
  storage), abuse signals (shared accounts, device-limit hits).
- The panel's agent on the VPS creates/extends/disables Xray users and reads
  traffic counters — the browser panel alone cannot touch the server.

## 6. Anti-abuse / ضد سوءاستفاده

- **Device/IP limits are enforced server-side** (Xray/agent config), not by
  the storefront or customer page — a web page cannot stop account sharing.
- Set per-user traffic caps + expiry on the server; disable expired/over-quota
  users automatically via the agent where possible.
- One subscription link per customer; rotate/revoke the link if it's shared
  publicly. Watch for one account used from many IPs/countries at once.
- Trials: short expiry, small quota, 1 device, and limit trials per person
  (e.g. one per Telegram account) to avoid trial farming.
- Keep order records (who paid, how much, tx id) — they are your evidence in
  disputes and your revenue source of truth until a backend exists.

## 7. Legal / tax note (brief) / نکته حقوقی و مالیاتی

- Selling VPN/subscription services may be regulated or restricted where you
  or your customers live; check local law before selling, and don't market
  the service for illegal use.
- Income from sales is generally taxable; keep records and, if it grows,
  register the business / get local tax advice. Payment gateways (ZarinPal,
  Stripe) have their own KYC, acceptable-use and tax-reporting rules.
- Publish clear terms for customers: fair-use limits, refund policy (e.g.
  before first use vs. after), support hours, and what happens at expiry.
- This guide is general information, not legal advice.

---

## خلاصه فارسی

- **ویترین فروش:** `templates/storefront.html` رو با قیمت‌های خودت و لینک
  ادمین واقعی (`https://t.me/REPLACE_WITH_ADMIN` رو عوض کن) منتشر کن؛
  فارسی/انگلیسی داره و فایل تکیه، بدون CDN.
- **صفحه مشتری:** `templates/customer.html` فعلاً **دمو** نشون می‌ده (مشخص
  علامت خورده)؛ مصرف/انقضای واقعی نیاز به اندپوینت بک‌اند روی سرور خودت داره.
- **روند فروش امروز (دستی):** پلن در پنل ← سفارش در چت ← پرداخت
  (کارت‌به‌کارت/کریپتو/درگاه) ← رسید ← ساخت/تمدید کاربر روی سرور ← ارسال
  لینک ساب ← ثبت سفارش و درآمد در پنل. کوپن، نماینده و تست هم در پنل ثبت
  می‌شن ولی اعمال نهاییشون با تأیید تو (یا بک‌اند) انجام می‌شه.
- **درگاه:** زرین‌پال (Merchant ID + تأیید callback در بک‌اند)، Stripe
  (وب‌هوک با امضا در بک‌اند)، یا کارت‌به‌کارت/کریپتو دستی. **هیچ کلید واقعی
  رو در HTML یا گیت‌هاب نذار**؛ فقط placeholder. فعال‌سازی خودکار فقط با
  بک‌اند ممکنه — صفحه استاتیک نمی‌تونه پرداخت رو تأیید کنه.
- **ضد سوءاستفاده:** محدودیت دستگاه و حجم سمت سرور اعمال می‌شه، نه با صفحه
  وب. لینک هر مشتری جدا باشه و در صورت پخش شدن عوضش کن.
- **قانونی/مالیاتی:** قوانین محل خودت و مشتری رو چک کن، درآمد رو ثبت کن و
  برای مشتری شرایط (مصرف منصفانه، بازگشت وجه، پشتیبانی) رو شفاف بنویس.
