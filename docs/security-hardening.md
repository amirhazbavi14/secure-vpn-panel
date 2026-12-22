# Security hardening

No setup is "absolutely secure". These steps reduce risk a lot; keep them maintained.

## Panel deployment & authentication
- The panel is a static page with **no login**. Anyone who can open it and has the browser data can see keys. Options, weakest → strongest:
  1. Use it only locally (open `index.html` on your own device).
  2. Host it behind your web server's authentication (e.g. nginx `auth_basic` over HTTPS, or a reverse-proxy auth like Authelia/oauth2-proxy) **with MFA (TOTP/WebAuthn)** enabled.
  3. Restrict by IP / only reachable through the VPN itself.
- Always serve over **HTTPS** if hosted. Never upload JSON backups or configs to public places; store backups encrypted (e.g. age, VeraCrypt, encrypted drive).

## Server basics
```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow OpenSSH
sudo ufw allow 51820/udp
sudo ufw enable
sudo apt install -y fail2ban unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades   # automatic security updates
```
- SSH: key-only login (`PasswordAuthentication no`), disable root password login, consider a non-standard port.
- Least privilege: a non-root sudo user for daily work; only root can read `/etc/wireguard` (`chmod 700 /etc/wireguard`, keys `600`).
- Keep the OS and WireGuard updated; reboot when kernel updates require it.

## Keys
- One key pair **per user/device** — never share a config between people.
- Rotate keys periodically and immediately if a device is lost or a config leaked: generate a new pair, update panel + server peer, revoke the old peer.
- The server private key never leaves the server. Client private keys live only in that client's config/QR and your encrypted backup.

## Kill switch (stop traffic if the VPN drops)
- **Windows:** WireGuard app → tunnel → *Block untunneled traffic (kill-switch)*.
- **macOS/iOS:** enable On-Demand; for a stricter setup use the app's on-demand rules for all networks.
- **Android:** Settings → Network → VPN → WireGuard → *Always-on VPN* + *Block connections without VPN*.
- **Linux:** firewall rules that only allow output via `wg0` (plus the endpoint IP for handshake) — test carefully so you don't lock yourself out; keep a console/SSH path via the provider.

## DNS & IPv6 leaks
- Set `DNS =` in the client config (the panel does this from server/settings) to a resolver you trust, reached through the tunnel.
- Test after connecting: use a DNS leak test site (e.g. dnsleaktest.com) and an IPv6 test (e.g. test-ipv6.com). You should see only the VPN-side resolver/IP.
- IPv6: if your server has no IPv6 tunnel, either include `::/0` in AllowedIPs (panel full-tunnel does) so IPv6 is blocked/routed, or disable IPv6 on the client. A config with only `0.0.0.0/0` can leak IPv6 traffic outside the tunnel.
- Browsers may use their own DNS-over-HTTPS; that's encrypted but bypasses your chosen resolver — set it deliberately in browser settings.

## Backups
- Back up `/etc/wireguard/` and the panel JSON export, **encrypted**, in two places. Test restoring once.
- A backup contains private keys: treat it like a password vault.

## Monitoring & health checks
- Manual: `sudo wg show` (handshakes, transfer), `journalctl -u wg-quick@wg0`.
- Simple automation: a cron/systemd timer that pings the server and alerts you (email/Telegram) if it's down; tools like Uptime Kuma work well. Real per-user traffic accounting and auto-expiry need a backend agent reading `wg show transfer` — the static panel cannot do this.
- Watch disk, bandwidth quota of your VPS, and certificate/domain expiry if you use a hostname endpoint.

## Checklist
- [ ] Firewall on, only SSH + WireGuard UDP open
- [ ] SSH keys only, fail2ban running, automatic security updates on
- [ ] Unique key per user, revocation process tested
- [ ] Kill switch enabled on clients, DNS/IPv6 leak tests pass
- [ ] Panel behind authentication + MFA (or local-only), HTTPS if hosted
- [ ] Encrypted backups of server config + panel data, restore tested
