# 🏠 NetworkHome instant tunnel + 35 tunnel models + national network (v2.5.0)

## English
**NetworkHome** is the new one-click instant tunnel: press the button (GUI 🏠 tab, web panel, or `.\panel.ps1 networkhome -HostName home.example.com`) and it auto-picks the best model — **VLESS+REALITY by default, SNI `www.speedtest.net`** — generates the link, a home LAN profile (192.168.0.0/16, 10.0.0.0/8, 172.16.0.0/12 direct), national-network split rules, and `networkhome.json` Xray config with local SOCKS `127.0.0.1:10808`. GUI can run/stop the proxy if `xray` is installed; otherwise it tells you where to download Xray-core.

### National network (Iran domestic split)
Direct: `domain:ir`, `geosite:category-ir`, `geoip:ir`, `shaparak.ir`, Iranian banking domains, private LAN. Proxy: everything else via VLESS. This keeps domestic services on the national network while foreign traffic uses the tunnel. Final behaviour depends on the client app routing (v2rayNG/Hiddify/sing-box rules).

### The 35 tunnel models (auto-select, VLESS default)
| # | Model | Status |
|---|---|---|
| 1 | VLESS+REALITY (default) | ✅ default |
| 2 | VLESS+WS+TLS | generator/template |
| 3 | VLESS+gRPC | generator/template |
| 4 | VLESS+XHTTP | generator/template |
| 5 | VLESS+HTTPUpgrade | generator/template |
| 6 | VLESS+QUIC | generator/template |
| 7 | VMess+WS+TLS | generator/template |
| 8 | VMess+gRPC | generator/template |
| 9 | Trojan+TLS | generator/template |
| 10 | Trojan+WS | generator/template |
| 11 | Shadowsocks 2022 | generator/template |
| 12 | Shadowsocks+plugin | generator/template |
| 13 | Hysteria2 | generator/template |
| 14 | TUIC v5 | generator/template |
| 15 | WireGuard | generator/template |
| 16 | AmneziaWG | generator/template |
| 17 | OpenVPN UDP | generator/template |
| 18 | OpenVPN TCP 443 | generator/template |
| 19 | IKEv2/IPsec | generator/template |
| 20 | L2TP/IPsec | generator/template |
| 21 | SSTP | generator/template |
| 22 | SSH SOCKS5 | generator/template |
| 23 | SSH local forward | generator/template |
| 24 | SSH remote forward | generator/template |
| 25 | wstunnel WS | generator/template |
| 26 | FRP reverse | generator/template |
| 27 | Cloudflare Tunnel | generator/template |
| 28 | Cloudflare Worker VLESS-WS | generator/template |
| 29 | Xray KCP | generator/template |
| 30 | Xray mKCP+seed | generator/template |
| 31 | DNS tunnel (iodine) | generator/template |
| 32 | ICMP tunnel | generator/template |
| 33 | NaiveProxy | generator/template |
| 34 | Juicity | generator/template |
| 35 | ShadowTLS | generator/template |

### Auto-update
GUI and terminal check GitHub on startup / `panel.ps1 update` (`install`, `self-update` aliases) and `git pull --ff-only`. The installer also creates a daily Windows Task Scheduler job **Secure VPN Panel Auto-Update** (no admin). Terminal install stays one line: `irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex`.

### Honest limits
Instant config ≠ instant server: the home/VPS endpoint must run Xray/WireGuard. No guaranteed filtering bypass or national-net access; split rules depend on client routing and up-to-date geo data.

## فارسی
NetworkHome تانل لحظه‌ای یک‌کلیکه است: مدل خودکار (پیش‌فرض VLESS)، پروفایل شبکه خانه و قوانین نت ملی (سایت‌های .ir و بانک‌ها مستقیم، بقیه از تانل) را می‌سازد و پروکسی Xray را اجرا/متوقف می‌کند. هر ۳۵ مدل تانل در جدول بالا هست. آپدیت خودکار روزانه و بررسی آپدیت هنگام شروع هم اضافه شد.
