# Subscription links on Cloudflare (Worker + KV)

This folder contains a small [Cloudflare Worker](https://developers.cloudflare.com/workers/)
that serves **subscription links** for Secure VPN Panel from your own domain:

```text
https://sub.example.com/sub/<token>
https://sub.example.com/sub/<token>?format=clash
https://sub.example.com/sub/<token>?format=singbox
```

The user pastes that one link into their client app (v2rayNG, Streisand,
Hiddify, Clash/Mihomo, sing-box, …). The app re-fetches it on a schedule,
so you can rotate servers, change quotas, or revoke a user centrally —
without sending them new configs. The response carries the standard
subscription headers clients understand:

| Header | Meaning |
|---|---|
| `subscription-userinfo` | `upload=…; download=…; total=…; expire=…` (bytes; `total=0` = unlimited, `expire=0` = never, `expire` is Unix seconds) |
| `profile-title` | Display name shown in the app (`base64:`-encoded UTF-8) |
| `content-disposition` | `attachment; filename="…"` |
| `content-type` | `text/plain; charset=utf-8` |
| `cache-control` | `no-store` (usage/quota must never be served stale) |
| `profile-update-interval` | `24` (hours between client refreshes) |

An unknown token returns a bare `404` — the endpoint reveals nothing
about which tokens exist.

> For the full domain setup (nameservers, panel on GitHub Pages, VPS
> records, SSL, cache/WAF rules) see
> [`../docs/domain-cloudflare.md`](../docs/domain-cloudflare.md).
> This README only covers deploying the Worker itself.

## How subscriptions are stored

Two options; they can be combined (KV is checked first).

### Option A — KV namespace `SUBS` (recommended, many users)

One KV entry per subscription: **key = token**, **value = JSON or plain text**.

JSON value (all fields except `body` are optional):

```json
{
  "body": "dmxlc3M6Ly9leGFtcGxl…",
  "bodyClash": "proxies:\n  - name: example\n    …",
  "bodySingbox": "{\"outbounds\": [ … ]}",
  "upload": 1073741824,
  "download": 5368709120,
  "total": 107374182400,
  "expire": 1893456000,
  "filename": "my-vpn.txt",
  "title": "My VPN"
}
```

- `body` — the plain subscription body: usually the base64 of a
  newline-separated list of `vless://`, `vmess://`, `trojan://`, …
  links (whatever your panel generates).
- `bodyClash` / `bodySingbox` — optional per-format variants, served
  when the link has `?format=clash` / `?format=singbox`. If a variant
  is missing, `body` is served instead, so one link never hard-fails.
- A value that is **not** JSON is served as-is as the plain body
  (no usage metadata; headers report zeros = unlimited / no expiry).

### Option B — environment fallback (one subscription, no KV)

Set Worker **secrets** (never commit real values):

```bash
npx wrangler secret put SUB_TOKEN   # token used in /sub/<token>
npx wrangler secret put SUB_BODY    # subscription body text
# optional: SUB_BODY_CLASH, SUB_BODY_SINGBOX,
#           SUB_UPLOAD, SUB_DOWNLOAD, SUB_TOTAL, SUB_EXPIRE,
#           SUB_FILENAME, SUB_TITLE
```

The token is compared in constant time. This is handy for a personal
single-user setup; use KV as soon as you have more than one user.

## Deploy

Prerequisites: a domain already active on Cloudflare (see the domain
guide), Node.js 18+, and a Cloudflare account (the free Workers plan
is enough: 100k requests/day).

```bash
cd cloudflare
cp wrangler.toml.example wrangler.toml
# edit wrangler.toml: your domain in `routes`, KV id below

npx wrangler login
npx wrangler kv namespace create SUBS
# paste the printed id into wrangler.toml [[kv_namespaces]]

npx wrangler deploy
```

DNS prerequisite for the route: `sub.example.com` needs a **proxied
(orange cloud)** record. Since the Worker answers `/sub/*` itself, a
dummy record is fine:

```text
A     sub   192.0.2.1    Proxied
```

(or `AAAA sub 100::` proxied). Only `/sub/*` is routed to the Worker;
any other path on that hostname goes to the (dummy) origin, so don't
use `sub.` for anything else.

### Add / update / revoke a subscription

Generate a long random token per user (this token **is** the password
for the link — treat it like one):

```bash
# 32 random bytes, URL-safe
openssl rand -base64 32 | tr '+/' '-_' | tr -d '=\n'
```

```bash
# add or update (JSON value)
npx wrangler kv key put --binding SUBS "<token>" \
  '{"body":"<base64-body>","total":107374182400,"expire":1893456000,"title":"My VPN"}'

# add a plain-text body from a file
npx wrangler kv key put --binding SUBS "<token>" --path ./sub.txt

# revoke a user immediately
npx wrangler kv key delete --binding SUBS "<token>"
```

> Note: KV is eventually consistent — a change can take up to ~60 s to
> be visible everywhere. That is fine for subscriptions.

Then give the user their link:

```text
https://sub.example.com/sub/<token>
```

### Test it

```bash
curl -i "https://sub.example.com/sub/<token>"
curl -i "https://sub.example.com/sub/<token>?format=clash"
curl -i "https://sub.example.com/sub/wrong-token"   # expect 404
```

You should see `200`, the headers from the table above, and your body.

## Security notes

- **Tokens are credentials.** Use ≥ 32 random bytes per user, one token
  per user/device, and revoke by deleting the KV key. Never reuse the
  panel admin password or a UUID you publish elsewhere as a token.
- Anyone holding the link can fetch the configs inside it. Send links
  over a private channel, and rotate the token if one leaks.
- Keep `cache-control: no-store` (already set) and add a Cloudflare
  cache-bypass rule for `/sub/*` so no shared cache ever stores a
  subscription — see the domain guide.
- The Worker itself holds no origin address and no server credentials;
  the configs inside `body` are the sensitive part, exactly as with any
  subscription system.


## v2.4.0 — 50 users / 90 days
`worker-50users.js`: 50 UUID users, 90-day expiry, VLESS default. Build it from the GUI Cloudflare tab with your API token, or deploy with wrangler + `USERS_JSON` env. See `docs/cloudflare-worker-50users.md`. Free-plan limits/ToS apply; set `ORIGIN` to your VPS Xray WS inbound for real traffic.
