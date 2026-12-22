# Other protocols — templates & notes

WireGuard is this panel's main protocol (fast, modern, simple). Templates below use **placeholders only**. Other protocols need their own server software; the panel does not generate or manage them (yet — see roadmap).

## OpenVPN
Mature, works almost everywhere, slower than WireGuard. Client template: [`examples/client-openvpn.ovpn.example`](../examples/client-openvpn.ovpn.example).
Server sketch (Debian/Ubuntu): install `openvpn easy-rsa`, build a CA, issue per-user certificates, run on UDP 1194 (or TCP 443 if UDP is blocked — slower). Revoke users via CRL. Prefer modern ciphers (`AES-256-GCM`, `tls-crypt`).

## Xray / VLESS
Xray-core with VLESS (+ REALITY or TLS) is popular where WireGuard UDP is blocked. Server config template: [`examples/xray-vless-server.json.example`](../examples/xray-vless-server.json.example); client link format:
```
vless://REPLACE_WITH_UUID@vpn.example.com:443?encryption=none&security=reality&sni=REPLACE_WITH_SNI&fp=chrome&pbk=REPLACE_WITH_PUBLIC_KEY&sid=REPLACE_WITH_SHORT_ID&type=tcp#MyServer
```
Generate UUIDs/keys with `xray uuid` and `xray x25519` on the server. Keep Xray updated; misconfiguration can expose the server — follow the upstream docs.

## Shadowsocks
Lightweight proxy (not a full VPN): template [`examples/shadowsocks.json.example`](../examples/shadowsocks.json.example). Use a modern AEAD cipher (`chacha20-ietf-poly1305` or `aes-256-gcm`) and a long random password per user where supported. System-wide routing needs a TUN-mode client.

## IKEv2/IPsec
Built into Windows, macOS, iOS and Android (strongSwan) — no extra app needed, good roaming. Server side usually strongSwan with certificates (Let's Encrypt works). More complex to set up correctly than WireGuard; choose it when native-client support matters most.

## Which one?
| Need | Suggestion |
|---|---|
| Best speed/simplicity | WireGuard |
| UDP blocked, need TCP 443 | OpenVPN TCP or Xray/VLESS |
| No app install allowed | IKEv2 (native clients) |
| Lightweight per-app proxy | Shadowsocks |

Running several protocols on one VPS is fine — firewall each port deliberately and document who has access to what.
