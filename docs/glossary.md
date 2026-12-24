# 📖 Glossary of terms — واژه‌نامه

Plain-language meanings for the words used in this panel and its docs.

| Term | Meaning |
|---|---|
| **VPN** | An encrypted tunnel between a device and a server; traffic appears to come from the server. |
| **VPS** | A rented virtual server on the internet — the machine your VPN runs on. |
| **WireGuard** | The modern, fast VPN protocol this panel mainly manages. |
| **Peer** | One side of a WireGuard tunnel (a user device, or another server). |
| **Public / private key** | A key pair: the public key is shared with the server, the private key stays secret on the device. |
| **Endpoint** | The server address + port a client connects to, e.g. `vpn.example.com:51820`. |
| **AllowedIPs** | Which destination networks go through the tunnel. `0.0.0.0/0` = everything (full tunnel). |
| **Split tunneling** | Only some traffic uses the VPN; the rest (e.g. domestic/national-network sites) goes direct. |
| **Handshake** | WireGuard's periodic key exchange; a recent handshake means the tunnel is alive. |
| **MTU** | Largest packet size on the tunnel; wrong MTU can stall pages (try 1280–1420). |
| **DNS leak** | DNS queries escaping outside the tunnel, revealing visited sites to the local network. |
| **Kill switch** | Blocks all traffic if the VPN drops, so nothing leaks unencrypted. |
| **Tunnel (SSH/FRP/…)** | Forwarding ports/proxy traffic through another machine; see [tunnels.md](tunnels.md). |
| **SOCKS proxy** | A proxy apps can use per-app (unlike a VPN, which is system-wide). |
| **Reverse tunnel** | A local service becomes reachable via a public server (FRP, SSH `-R`, Cloudflare Tunnel). |
| **Site-to-site** | A permanent tunnel joining two networks/servers. |
| **Backend agent** | The small program on your VPS that lets this panel see/control WireGuard peers. |
| **Token** | A long random secret proving the panel may talk to the agent — treat it like a password. |
| **QR config** | A QR code containing a client config (including its private key — never share publicly). |
| **Subscription link** | One link/text bundle containing a user's configs for import into client apps. |
| **NAT / forwarding** | Letting packets pass between networks on a server (`ip_forward`). |
| **CIDR** | Network notation like `10.8.0.0/24` (the `/24` = 254 usable hosts). |

## واژه‌های کلیدی به فارسی

- **تانل**: مسیر رمزنگاری‌شده یا فورواردشده بین دو دستگاه/سرور.
- **نت ملی**: شبکه داخلی؛ با تونل تقسیم‌شده سایت‌های داخلی مستقیم و بقیه از VPN رد می‌شوند.
- **کلید خصوصی**: راز دستگاه شماست؛ هرگز منتشرش نکنید. **کلید عمومی** روی سرور قرار می‌گیرد.
- **سرور مجازی (VPS)**: ماشینی که VPN شما روی آن اجرا می‌شود؛ خود پنل به‌تنهایی VPN نمی‌دهد.
