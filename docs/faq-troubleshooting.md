# FAQ & troubleshooting

## FAQ
**Does the panel give me a VPN?** No — it manages configs for a server you own. See [server setup](server-setup.md).

**Where is my data stored?** Only in your browser (`localStorage`). Clearing site data erases it — export a JSON backup first. Backups contain private keys; encrypt them.

**Can I share one config with several people?** Don't. One key pair per user/device, so you can revoke one person without breaking everyone.

**Why doesn't disabling/expiry in the panel cut the user off?** The static panel can't reach your server. Remove their `[Peer]` block on the server (see server setup → revoking). Automatic enforcement needs a backend.

**Is the QR code safe to send?** It contains the private key — send it like a password, over a channel you trust, never publicly.

## Connection fails / no handshake
Check in order:
1. Server running? `sudo systemctl status wg-quick@wg0` and `sudo wg show`.
2. Endpoint correct (hostname resolves, port matches `ListenPort`, UDP)?
3. Firewall: `sudo ufw status` — WireGuard UDP port open; also check your VPS provider's cloud firewall/security group.
4. Keys match: client config's server `PublicKey` = server's public key; server peer `PublicKey` = client's public key. A swapped key is the #1 cause.
5. Client IP unique and inside the subnet; server peer `AllowedIPs` is that IP `/32`.
6. NAT/forwarding: `sysctl net.ipv4.ip_forward` = 1; PostUp interface name (`eth0`) matches the real one.
7. Try another network (mobile data vs Wi-Fi) to see if UDP is blocked locally; if so, consider OpenVPN TCP 443 / Xray (see [protocols](protocols.md)) or a different WireGuard port.

## Handshake OK but no internet
- DNS: try `DNS = 1.1.1.1` in the client config; test `ping 1.1.1.1` vs `ping example.com` to separate routing from DNS.
- MTU: pages stall/half-load → lower MTU (panel Settings) to 1380, then 1280, and re-export the config.
- AllowedIPs missing `0.0.0.0/0` in full-tunnel mode, or LAN subnet conflict.

## Slow speed
- Pick a server geographically close to users; test speed with and without VPN on the same network (e.g. speedtest.net / fast.com) at the same time of day.
- Check server CPU/bandwidth quota; WireGuard is fast, but a throttled VPS or router CPU caps throughput.
- Wi-Fi vs wired, MTU too high (fragmentation), and double VPNs all hurt.
- Speed-test guidance: run 3 tests each way, note ping + download + upload, change one variable at a time (server location → MTU → protocol).

## Domestic (national network) sites break
See [split tunneling](split-tunneling-national-network.md): route domestic traffic direct (split AllowedIPs or per-app), watch DNS, reconnect fully after changes.

## Updating the panel
Pull the latest release / refresh the GitHub Pages site; your browser data stays. Export a backup before big updates. Changes are listed in [CHANGELOG.md](../CHANGELOG.md) — updates ship weekly.

## Panel shows an error / something looks broken (v1.2.0 Stable)
- Open the **Logs & errors** tab: every error, warning, VPS attempt and
  import/export is recorded there (tokens/keys are redacted). Filter by
  level, search, then **Export log** if you need to share it for support.
- Run **🩺 Self-check** in the same tab: it verifies local storage, crypto /
  X25519 support, service worker, network and counts logged errors.
- If saved data was corrupt, the panel keeps a backup copy in the browser
  (`localStorage` key starting `svp-state-corrupt-`), starts clean and tells
  you in the log instead of crashing. Restore from your JSON backup.
- "Could not save (storage full/blocked)": export a JSON backup, then erase
  old data or allow site storage for this page.

## How do I make a tunnel (SSH / FRP / Cloudflare / site-to-site)?
Use the **🚇 Tunnels** tab to generate ready-to-run commands/configs, then
follow [tunnels.md](tunnels.md) for setup, security and troubleshooting.
