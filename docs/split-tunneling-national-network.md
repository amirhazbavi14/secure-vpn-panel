# Split tunneling & domestic (national network) routes

Goal many users have: **domestic services** (banking, government, local sites — in Iran often called the national network / شبکه ملی) should open directly with a domestic IP, while other traffic goes through the VPN. This is split tunneling.

> Honest note: whether domestic services accept your connection depends on the IP they see and their own policies. Split tunneling can route domestic traffic directly from your device, but nothing can guarantee a given service will work, and results depend on your ISP, server location and the service. Test with your own network.

## How WireGuard routing works
`AllowedIPs` in the client `[Peer]` section decides which destination IPs go into the tunnel:
- **Full tunnel:** `AllowedIPs = 0.0.0.0/0, ::/0` — everything via VPN. Domestic sites see the server's (foreign) IP and may refuse or be slow.
- **Split tunnel:** list only the ranges that should use the VPN; everything else goes direct. The panel supports this per user (**Routing mode → Split tunnel**, custom AllowedIPs).

## Option 1 — VPN for everything except domestic ranges
WireGuard has no "exclude" syntax; you must enumerate the complement ranges, which is error-prone by hand. Practical approaches:
- Use a maintained route-list generator for your country's IP ranges to produce the complement `AllowedIPs` list, paste it into the panel's split-mode field, and regenerate configs when ranges change. Review any third-party list before trusting it.
- On **Windows**, the WireGuard app accepts the same AllowedIPs list; some third-party clients add an exclusion UI — verify what they generate.

## Option 2 — Per-app split tunneling (often simpler)
- **Android:** WireGuard app → tunnel → *All applications* → select only the apps that should use the VPN; banking/domestic apps stay direct (or vice versa).
- **Windows:** the official app is per-tunnel, not per-app. Alternatives: run domestic services in a browser profile while the tunnel uses split AllowedIPs, or use a client/router that supports per-app rules — check its privacy/trustworthiness first.
- **Routers (OpenWrt):** policy-based routing (`pbr` package) can send specific LAN devices or destination ranges via VPN and the rest direct.

## DNS choices
- If domestic sites must resolve to domestic CDN IPs, the DNS resolver matters as much as routing. With full tunnel + foreign DNS, domestic domains may resolve to foreign endpoints.
- Options: use a resolver reachable through the tunnel for privacy (panel default), or split DNS (domestic domains → domestic resolver, others → tunnel resolver) via your OS/router. Split DNS is an advanced setup; a wrong config can leak queries — test with a DNS leak test afterwards.

## Example
User who wants only a few foreign services via VPN and everything else (including domestic) direct:
```ini
[Peer]
PublicKey = REPLACE_WITH_SERVER_PUBLIC_KEY
Endpoint = vpn.example.com:51820
# Only these destination ranges use the tunnel (replace with real ranges):
AllowedIPs = 203.0.113.0/24, 198.51.100.0/24
PersistentKeepalive = 25
```
(203.0.113.0/24 and 198.51.100.0/24 are documentation-only example ranges.)

## Troubleshooting domestic sites
- Site refuses foreign IP → it is seeing the VPN exit IP: switch that user/app to split mode or per-app exclusion, then fully reconnect.
- Site loads but payments fail → often IP + DNS mismatch; check DNS resolution path and clear app cache.
- Domestic site slow on full tunnel → traffic hairpins through the foreign server; split routing fixes this.
- Everything breaks after adding routes → AllowedIPs typo or overlapping LAN subnet (e.g. home LAN also `10.8.0.0/24`); change the VPN subnet.
- IPv6: domestic IPv6 may bypass an IPv4-only split config; include `::/0` handling deliberately (see security doc).
