# 🚇 Tunnels — SSH, WireGuard site-to-site, Cloudflare, FRP, wstunnel

The panel's **🚇 Tunnels** tab generates ready-to-run commands/configs in your
browser. Nothing is sent anywhere. Replace every `REPLACE_WITH_…` placeholder,
and never share real keys or tokens.

> Honest scope: a tunnel moves traffic between machines you control. It does
> not by itself give you a VPN service, and exposing a port can expose the
> service behind it — firewall deliberately.

## Which tunnel for what?

| Tunnel | Use it when |
|---|---|
| SSH SOCKS | You want a quick proxy through your VPS for a browser/app |
| SSH local forward | A service on/near the VPS should look local (e.g. a database) |
| SSH remote forward | A local service must be reachable from the VPS |
| WireGuard site-to-site | Two networks/servers should route to each other permanently |
| Cloudflare Tunnel | A local web service should get a public HTTPS hostname without opening ports |
| FRP | A local TCP/UDP service must be reachable via your VPS (reverse tunnel) |
| wstunnel | Only HTTP(S)/WebSocket traffic passes; carry TCP/UDP inside it |

## 1. SSH tunnel (SOCKS / local / remote)

Requirements: SSH access to your VPS, ideally key-based (`ssh-copy-id`).

```sh
# SOCKS5 proxy on 127.0.0.1:1080 through the VPS
ssh -p 22 -N -o ServerAliveInterval=30 -D 127.0.0.1:1080 root@vps.example.com

# Local forward: localhost:8080 -> 127.0.0.1:8080 on the VPS side
ssh -p 22 -N -L 127.0.0.1:8080:127.0.0.1:8080 root@vps.example.com

# Remote forward: VPS port 9000 -> your local 127.0.0.1:8080
ssh -p 22 -N -R 127.0.0.1:9000:127.0.0.1:8080 root@vps.example.com
```

- Keep it alive/reconnecting with `autossh -M 0 …` (same flags).
- Remote forwards bind to the VPS loopback by default. `GatewayPorts yes`
  in the server's `sshd_config` makes them public — only with a firewall
  rule and a service that is safe to expose.
- Troubleshooting: `Permission denied` = key/user; `Address already in use`
  = local port busy, pick another; add `-v` to debug.

## 2. WireGuard site-to-site (server ↔ server)

1. On **each** server generate keys: `wg genkey | tee privatekey | wg pubkey > publickey`
2. Use the panel generator (or the template it prints) to write
   `/etc/wireguard/wg1.conf` on both sides with each other's public key and
   `AllowedIPs` covering the tunnel `/30` **and** the remote subnet.
3. Enable forwarding on both: `sysctl -w net.ipv4.ip_forward=1` and make it
   permanent in `/etc/sysctl.d/`.
4. Firewall: allow UDP `51821` (or your port) and forwarding between the
   tunnel interface and the LAN; NAT only if you actually need it.
5. Start: `systemctl enable --now wg-quick@wg1`
6. Check: `wg show wg1` (handshake + transfer), then ping the tunnel IPs
   (`10.99.0.1` / `10.99.0.2`) and a host in the remote subnet.

Troubleshooting: no handshake = endpoint/port/firewall or wrong public key;
handshake but no LAN traffic = forwarding off, missing route, or
`AllowedIPs` missing the remote subnet.

## 3. Cloudflare Tunnel (cloudflared)

Expose a local web service at a public hostname **without opening inbound
ports**. You need a domain on Cloudflare.

```sh
cloudflared tunnel login
cloudflared tunnel create secure-vpn-panel
cloudflared tunnel route dns secure-vpn-panel panel.example.com
cloudflared tunnel run secure-vpn-panel        # with ~/.cloudflared/config.yml
cloudflared service install                    # optional: run as a service
```

The panel generates the `config.yml` ingress file. Protect the hostname with
Cloudflare Access if the service is private. Keep the credentials JSON /
tunnel token secret.

## 4. FRP reverse tunnel

FRP (frps on the VPS, frpc locally) publishes a local TCP/UDP service on a
VPS port. Always set a long random `auth.token` on both sides and firewall
`bindPort` (7000) + the remote ports you publish. The panel generates both
`frps.toml` and `frpc.toml`. Anyone who can reach the published port reaches
your local service — treat it as public.

## 5. wstunnel (TCP/UDP over WebSocket)

[wstunnel](https://github.com/erebe/wstunnel) carries TCP/UDP inside a
WebSocket, useful where only HTTP(S) passes. Run `wstunnel server` on the
VPS (ideally behind your HTTPS reverse proxy with WebSocket upgrade), then
`wstunnel client -L …` locally. UDP mode can carry WireGuard, with extra
overhead and latency — a fallback, not the first choice.

## Security checklist

- Key-based SSH only; disable password login on the VPS.
- Bind forwards to `127.0.0.1` unless you deliberately publish them.
- Firewall every published port; know which service answers there.
- Rotate tunnel tokens/keys if a config file leaks.
- Generated files can contain placeholders for secrets — after filling them
  in, store them like passwords and never commit them to git.

---

## خلاصه فارسی

تب **🚇 تانل‌ها** در پنل، دستور و کانفیگ آماده برای ساخت تانل روی سرور خودتان
تولید می‌کند: تانل SSH (پروکسی SOCKS و فوروارد پورت)، وایرگارد سرور‌به‌سرور
(site-to-site)، تانل کلادفلر برای انتشار سرویس محلی با دامنه، FRP برای
دسترسی معکوس از طریق VPS و wstunnel برای عبور TCP/UDP از داخل WebSocket.
همه‌چیز داخل مرورگر ساخته می‌شود؛ جای‌خالی‌های `REPLACE_WITH_…` را با مقادیر
واقعی خودتان پر کنید، کلید و توکن واقعی را هرگز منتشر نکنید و هر پورتی را
که باز می‌کنید با فایروال محدود کنید.
