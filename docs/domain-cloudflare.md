# Custom domain + Cloudflare guide

How to put Secure VPN Panel, your VPS, and **subscription links** behind
your own domain with Cloudflare in front:

```text
panel.example.com   → the panel web UI (GitHub Pages)
sub.example.com     → subscription links (Cloudflare Worker + KV)
vpn.example.com     → your VPS (WireGuard / VPN protocols)
agent.example.com   → optional: panel agent / API on the VPS over HTTPS
```

Replace `example.com` with your real domain everywhere below.
The subscription URL format is:

```text
https://sub.example.com/sub/<token>
https://sub.example.com/sub/<token>?format=clash     (Clash/Mihomo variant)
https://sub.example.com/sub/<token>?format=singbox   (sing-box variant)
```

> **Honest limits first.** Cloudflare's free proxy carries HTTP/HTTPS
> (and WebSocket) traffic only. It does **not** proxy WireGuard or
> other raw UDP/TCP VPN protocols — those hostnames must stay
> DNS-only (grey cloud), which means their IP is public. The Worker
> serves subscription *links*; it is not a VPN server and does not
> carry VPN traffic. Your VPS still does the actual VPN work.

---

## 1. Add the domain to Cloudflare

1. Buy a domain at any registrar (or use one you already own).
2. Create a free account at <https://dash.cloudflare.com> →
   **Add a site** → enter your domain → choose the **Free** plan.
3. Cloudflare scans existing DNS records. Review them; delete records
   you don't recognise (especially old `A` records pointing at servers
   you don't control).
4. Cloudflare shows **two nameservers**, e.g.
   `ada.ns.cloudflare.com` and `bob.ns.cloudflare.com` (yours will differ).
5. At your **registrar**, replace the domain's nameservers with those
   two. This is the one step only you can do, in the registrar's panel.
6. Wait for the zone status in Cloudflare to become **Active**
   (usually minutes, can take a few hours). Everything below assumes
   the zone is active.

## 2. DNS records

Create these in Cloudflare → your domain → **DNS → Records**.
The **Proxy status** column is the important part:

| Type | Name | Content | Proxy status | Purpose |
|---|---|---|---|---|
| CNAME | `panel` | `amirhazbavi14.github.io` | **DNS only** (grey) at first, see §3 | Panel UI on GitHub Pages |
| A | `vpn` | `<your VPS IPv4>` | **DNS only** (grey) — mandatory | WireGuard / VPN protocols (UDP) |
| AAAA | `vpn` | `<your VPS IPv6>` (if it has one) | **DNS only** (grey) | Same, over IPv6 |
| A | `sub` | `192.0.2.1` (dummy) | **Proxied** (orange) | Subscription Worker route (§5) |
| A | `agent` | `<your VPS IPv4>` | **Proxied** (orange) | Panel agent / API over HTTPS (§6) |

Notes:

- **Why `vpn` must be grey:** the orange-cloud proxy only forwards
  HTTP/HTTPS/WebSocket on specific ports. WireGuard (UDP 51820 by
  default) and most other VPN protocols would simply stop working
  behind it. Grey cloud = plain DNS, clients connect straight to the
  VPS. (Cloudflare Spectrum can proxy other protocols, but it is a
  paid add-on and still doesn't do generic UDP on the free plan.)
- **Why `sub` uses a dummy IP:** the Worker answers `/sub/*` itself,
  before any origin is contacted, so the record only needs to exist
  and be proxied for the route to attach. `192.0.2.1` is from the
  TEST-NET-1 documentation range and routes nowhere. `AAAA sub 100::`
  proxied works too. Don't use the `sub` hostname for anything else.
- **Why `agent` is orange:** the panel agent speaks HTTPS, so it can
  hide behind the proxy — origin IP hidden, Cloudflare TLS in front.
  Only proxy it if the agent really is HTTPS on 443 (or another
  Cloudflare-supported HTTPS port). If your agent uses a custom
  non-HTTP port or client-certificate (mTLS) auth that the proxy
  would break, keep it grey or use a Tunnel (§7) instead.
- If you also want the **apex** (`example.com` itself) on GitHub
  Pages, add four `A` records for `@` pointing at GitHub Pages:
  `185.199.108.153`, `185.199.109.153`, `185.199.110.153`,
  `185.199.111.153` (DNS only), plus optionally the matching `AAAA`
  records `2606:50c0:8000::153`, `2606:50c0:8001::153`,
  `2606:50c0:8002::153`, `2606:50c0:8003::153`. The subdomain setup
  above is simpler and recommended.

## 3. Panel on GitHub Pages with a custom domain

The panel is published from the GitHub repository
(`amirhazbavi14/secure-vpn-panel`) via GitHub Pages. To serve it at
`panel.example.com`:

1. DNS: the `panel` CNAME from §2 → `amirhazbavi14.github.io`,
   **DNS only (grey)** while setting up, so GitHub can verify the
   domain and issue its certificate.
2. In the repository, add a file named exactly **`CNAME`** in the
   publishing root (the same folder Pages serves `index.html` from)
   containing one line:

   ```text
   panel.example.com
   ```

   Commit and push it. (Setting the custom domain in the Pages
   settings UI in the next step creates this file for you if it
   doesn't exist — either way, the file must be in the repo.)
3. GitHub repo → **Settings → Pages → Custom domain** → enter
   `panel.example.com` → **Save**. Wait for the DNS check to pass
   (green tick; can take up to an hour, usually minutes).
4. Tick **Enforce HTTPS** once it becomes available (GitHub issues a
   Let's Encrypt certificate automatically; this can take a while
   after the DNS check passes). Until then the site may warn or
   redirect oddly — that's normal, just wait.
5. Optional, afterwards: you may switch the `panel` record to
   **Proxied (orange)** to get Cloudflare caching/WAF in front of the
   panel. If you do, set SSL mode to **Full (Strict)** (§8) — GitHub
   Pages presents a valid certificate for your domain, so Strict
   works. If anything breaks (redirect loops, certificate errors),
   switch back to grey; the panel works fine DNS-only.

## 4. VPS hostname (`vpn.example.com`)

1. The grey-cloud `A`/`AAAA` records from §2 are all Cloudflare does
   here — plain DNS.
2. Point your client configs at `vpn.example.com` instead of the raw
   IP, so you can move the VPS later by changing one DNS record.
3. Open the protocol ports in the VPS firewall (e.g. UDP 51820 for
   WireGuard). Cloudflare is not in this path at all.
4. Because grey cloud publishes the VPS IP, treat that IP as public:
   keep SSH key-only, firewall everything you don't serve, and see
   §10 for keeping the *other* hostnames' origins hidden.

## 5. Subscription links (`sub.example.com` + Worker)

The Worker code and deploy steps live in
[`../cloudflare/README.md`](../cloudflare/README.md). Summary:

1. Create the proxied dummy `sub` record (§2).
2. `cd cloudflare && cp wrangler.toml.example wrangler.toml`, put your
   domain in the route (`sub.example.com/sub/*`) and your KV
   namespace id in `[[kv_namespaces]]`.
3. `npx wrangler kv namespace create SUBS`, then `npx wrangler deploy`.
4. Add one KV entry per user: key = secret token, value = JSON
   `{"body": "…", "total": …, "expire": …, "title": "…"}` (optional
   `bodyClash` / `bodySingbox` variants, `upload` / `download`,
   `filename`), or a plain-text body. A single-user setup can skip KV
   and use the `SUB_TOKEN` / `SUB_BODY` Worker secrets instead.
5. Give each user their link:
   `https://sub.example.com/sub/<token>`
   (append `?format=clash` or `?format=singbox` for those clients).
6. Test: `curl -i https://sub.example.com/sub/<token>` → `200` with
   `subscription-userinfo`, `profile-title`, `cache-control: no-store`
   headers; a wrong token → `404`.

The route pattern is `sub.example.com/sub/*` — only that path goes to
the Worker. Nothing else should be served from the `sub` hostname.

## 6. Agent / API hostname (`agent.example.com`)

If the panel talks to an agent on your VPS over HTTPS:

1. Proxied (orange) `A` record → VPS IP (§2).
2. The VPS must serve a **valid certificate for `agent.example.com`**
   (Let's Encrypt, or a Cloudflare Origin CA certificate) because §8
   sets Full (Strict).
3. Firewall the VPS so its HTTPS port only accepts connections from
   [Cloudflare's IP ranges](https://www.cloudflare.com/ips/) —
   otherwise anyone who learns the origin IP can bypass Cloudflare.
   (Don't apply that restriction to the WireGuard UDP port; VPN
   clients connect directly.)
4. If the agent needs a non-HTTP port, mTLS, or you don't want the
   VPS IP in DNS at all, use a Tunnel instead (§7).

## 7. Alternative: Cloudflare Tunnel (no public origin at all)

For the **panel agent/API** (HTTP/HTTPS), a
[Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/)
avoids exposing the VPS IP and opening inbound ports entirely:

1. Cloudflare dashboard → **Zero Trust → Networks → Tunnels** →
   create a tunnel, install `cloudflared` on the VPS with the shown
   command/token.
2. Add a public hostname `agent.example.com` → service
   `http://localhost:<agent-port>` in the tunnel settings.
3. Cloudflare creates the DNS record for you; no `A` record with your
   VPS IP exists, and the VPS firewall can deny all inbound traffic
   except the VPN protocol ports.
4. Optionally protect `agent.example.com` with Cloudflare Access
   (login / service-token policy) so only your panel can reach it.

Tunnel does **not** replace the grey-cloud `vpn` record for public
WireGuard clients: arbitrary UDP to arbitrary clients is not what
Tunnel public hostnames do. (Private-network routing through Tunnel +
the WARP client exists, but every user would need WARP and a Zero
Trust enrolment — a different product shape.)

## 8. SSL/TLS settings

Cloudflare → your domain → **SSL/TLS**:

- **Encryption mode: Full (Strict).** Cloudflare validates the origin
  certificate. Never use "Flexible" — it leaves the
  Cloudflare→origin leg unencrypted and causes redirect loops with
  origins that force HTTPS. Origins here can all present valid certs:
  GitHub Pages (automatic), VPS agent (Let's Encrypt or Origin CA),
  Worker (terminated by Cloudflare itself).
- **Edge Certificates → Always Use HTTPS: On.**
- **Automatic HTTPS Rewrites: On** (harmless, helps mixed content).
- **HSTS:** optional; enable only once you're sure every hostname
  works over HTTPS — it is sticky in browsers. Start with a short
  max-age, no preload.
- Minimum TLS version: **1.2**.

## 9. Cache and WAF rules for `/sub/*`

Subscription responses contain per-user configs and live quota data.
The Worker already sends `cache-control: no-store`, but belt and
braces:

1. **Cache rule (bypass):** Cloudflare → **Caching → Cache Rules** →
   Create rule: *If* `Hostname equals sub.example.com` *and*
   `URI Path starts with /sub/` → **Cache eligibility: Bypass cache**.
   (On plans with Page Rules instead: `sub.example.com/sub/*` →
   Cache Level: Bypass.) Apply the same idea to `agent.example.com`
   API paths.
2. **Rate limiting:** **Security → WAF → Rate limiting rules** →
   e.g. `Hostname equals sub.example.com` and path starts with
   `/sub/` → more than **60 requests / minute / IP** → Block (or
   Managed Challenge) for 10 minutes. Legit clients refresh a few
   times a day; this only bites token-guessing/scraping. Keep the
   threshold generous enough for users behind shared NAT/CGNAT.
3. **Managed rules / Bot Fight Mode:** if subscription fetches start
   failing in client apps (403/challenge pages — apps can't solve
   challenges), add a WAF custom rule to **skip** Bot Fight / managed
   rules for `sub.example.com/sub/*`, and rely on the secret token +
   rate limit instead. Test with the real client apps after changing
   WAF settings.
4. The token is the credential: ≥ 32 random bytes per user, one per
   user/device, revoke by deleting the KV entry. See
   [`../cloudflare/README.md`](../cloudflare/README.md#security-notes).

## 10. Hiding the origin IP

- `sub.example.com` reveals nothing: the Worker runs on Cloudflare's
  edge and the DNS record is a dummy.
- `panel.example.com` points at GitHub Pages — no VPS IP involved.
- `agent.example.com` proxied (orange) hides the VPS IP **only if**
  that IP doesn't appear elsewhere: the grey-cloud `vpn` record
  publishes the same VPS IP by design. If hiding it matters, use a
  **second IP** (or second VPS) for the agent, or a Tunnel (§7) and
  no agent `A` record at all.
- Don't put the VPS IP in public configs, READMEs, or certificate
  transparency-visible hostnames you then proxy — history (passive
  DNS, old records) remembers. If an origin IP leaks and gets
  attacked directly, firewall HTTPS to Cloudflare ranges (§6) and
  rotate the IP.
- Keep grey-cloud hostnames minimal: only what must be direct
  (VPN protocols) gets a grey record.

## 11. Exact manual steps, in order (checklist)

1. ☐ Buy/choose the domain.
2. ☐ Add the domain to Cloudflare (Free plan); review imported DNS.
3. ☐ At the registrar, set the two Cloudflare nameservers; wait for
   the zone to show **Active**.
4. ☐ Create DNS records (§2): `panel` CNAME → `amirhazbavi14.github.io`
   (grey), `vpn` A/AAAA → VPS (grey), `sub` A → `192.0.2.1` (orange),
   `agent` A → VPS (orange, if used).
5. ☐ GitHub repo: add `CNAME` file containing `panel.example.com`;
   **Settings → Pages → Custom domain** = `panel.example.com`; wait
   for DNS check; enable **Enforce HTTPS** (§3).
6. ☐ VPS: valid certificate for `agent.example.com` (if used);
   firewall HTTPS to Cloudflare IP ranges; WireGuard UDP open (§4, §6).
   — or set up a Tunnel for the agent instead (§7).
7. ☐ Deploy the subscription Worker: KV namespace `SUBS`, route
   `sub.example.com/sub/*`, `wrangler deploy` (§5).
8. ☐ SSL/TLS: **Full (Strict)**, Always Use HTTPS, min TLS 1.2 (§8).
9. ☐ Cache-bypass rule for `sub.example.com/sub/*`; rate-limit rule
   for `/sub/*` (§9).
10. ☐ Add a test subscription to KV; `curl -i` the link; import it
    into a real client app; confirm quota/expiry/title show up and a
    wrong token returns `404`.
11. ☐ Create per-user tokens, send each user only their own link,
    and note how you'll revoke (delete the KV key).

---

## خلاصهٔ فارسی (گام‌به‌گام)

هدف: پنل، سرور و لینک‌های اشتراک روی دامنهٔ خودت با کلودفلر:

```text
panel.example.com   ← پنل (GitHub Pages)
sub.example.com     ← لینک اشتراک (Worker + KV)
vpn.example.com     ← سرور VPS (وایرگارد و پروتکل‌های VPN)
agent.example.com   ← ایجنت/ API روی VPS با HTTPS (اختیاری)
```

فرمت لینک اشتراک: `https://sub.example.com/sub/<token>`
(برای کلش: `?format=clash` و برای سینگ‌باکس: `?format=singbox` در انتهای لینک.)

**نکتهٔ مهم:** پروکسی رایگان کلودفلر (ابر نارنجی) فقط HTTP/HTTPS را رد می‌کند،
نه وایرگارد و UDP را؛ پس هاست `vpn` حتماً باید **ابر خاکستری (DNS only)** باشد
و IP سرور در آن دیده می‌شود. Worker فقط لینک اشتراک می‌دهد، خودش سرور VPN نیست.

### مراحل به ترتیب

1. **دامنه بخر** و در <https://dash.cloudflare.com> با **Add a site** به کلودفلر
   اضافه‌اش کن (پلن Free). رکوردهای DNS واردشده را بررسی و اضافی‌ها را پاک کن.
2. **نیم‌سرورها:** کلودفلر دو نیم‌سرور می‌دهد؛ در پنل شرکت فروشندهٔ دامنه
   (رجیسترار) نیم‌سرورهای دامنه را با همان دو تا عوض کن. صبر کن وضعیت دامنه
   در کلودفلر **Active** شود.
3. **رکوردهای DNS** را در کلودفلر بساز:
   - `panel` از نوع **CNAME** به `amirhazbavi14.github.io` — ابر **خاکستری**
   - `vpn` از نوع **A** به IP سرور VPS — ابر **خاکستری** (برای وایرگارد اجباری)
   - `sub` از نوع **A** به `192.0.2.1` (IP ساختگی) — ابر **نارنجی** (Worker جواب می‌دهد)
   - `agent` از نوع **A** به IP سرور — ابر **نارنجی** (فقط اگر ایجنت HTTPS داری)
4. **پنل روی گیت‌هاب:** در ریپو فایلی به نام `CNAME` بساز که فقط داخلش نوشته:
   `panel.example.com` — بعد در گیت‌هاب: **Settings → Pages → Custom domain**
   همان را وارد و Save کن، صبر کن چک DNS سبز شود، سپس **Enforce HTTPS** را فعال کن.
5. **سرور VPS:** برای `agent.example.com` گواهی معتبر بگیر (Let's Encrypt)؛
   پورت HTTPS را در فایروال فقط برای IPهای کلودفلر باز بگذار؛ پورت UDP وایرگارد
   (مثلاً 51820) برای همه باز باشد. جایگزین امن‌تر برای ایجنت: **Cloudflare Tunnel**
   تا IP سرور اصلاً در DNS نباشد و هیچ پورت ورودی لازم نباشد (برای وایرگارد
   عمومی جواب نمی‌دهد، فقط برای ایجنت/پنل).
6. **Worker لینک اشتراک:** طبق [`../cloudflare/README.md`](../cloudflare/README.md):
   فضای KV به نام `SUBS` بساز، `wrangler.toml.example` را کپی و دامنه‌ات را در
   مسیر `sub.example.com/sub/*` بگذار و `npx wrangler deploy` بزن. برای هر کاربر
   یک توکن تصادفی بلند بساز و اشتراکش را در KV ذخیره کن (کلید = توکن، مقدار =
   JSON شامل `body` و حجم/انقضا)؛ حذف کلید یعنی قطع فوری اشتراک آن کاربر.
7. **SSL:** در کلودفلر → SSL/TLS حالت را روی **Full (Strict)** بگذار،
   **Always Use HTTPS** را روشن کن، حداقل TLS را 1.2 بگذار. هیچ‌وقت Flexible نگذار.
8. **کش و امنیت:** یک Cache Rule بساز که مسیر `/sub/*` روی `sub.example.com`
   **Bypass cache** شود (لینک اشتراک نباید کش شود) و یک Rate Limit برای همان
   مسیر (مثلاً بیشتر از ۶۰ درخواست در دقیقه از یک IP → بلاک). اگر اپ‌های
   کلاینت خطای 403 گرفتند، برای مسیر `/sub/*` قانون رد شدن از Bot Fight بگذار.
9. **مخفی ماندن IP سرور:** `sub` و `panel` چیزی لو نمی‌دهند؛ اما `vpn` خاکستری
   IP سرور را عمومی می‌کند. اگر مهم است، برای ایجنت IP دوم یا Tunnel استفاده کن.
10. **تست نهایی:** با `curl -i https://sub.example.com/sub/<token>` هدرهای
    `subscription-userinfo` و `cache-control: no-store` را ببین، لینک را در یک
    اپ واقعی وارد کن، و مطمئن شو توکن اشتباه `404` می‌دهد. بعد برای هر کاربر
    توکن جدا بساز و فقط لینک خودش را برایش بفرست؛ توکن مثل رمز عبور است.
