# svp-tool — C++ edition (secure-vpn-panel v2.0.0)

A small native C++17 command-line helper for **secure-vpn-panel**. No external
libraries, no network code: it generates and validates WireGuard client
configs, checks key format, does IP/CIDR math, suggests the next free IP and
views/filters panel or agent log files — all offline, on your own machine.

> **Honest scope:** this is a helper tool, not a VPN server. It does not
> create tunnels, route traffic, or connect anywhere. A real VPN still needs
> your own VPS/server running WireGuard (or another protocol) — see the main
> project README.

## Build

With Make (g++):

```bash
cd cpp
make            # g++ -std=c++17 -O2 -Wall -Wextra -o svp-tool main.cpp
./svp-tool help
```

With CMake:

```bash
cd cpp
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
./build/svp-tool help
```

On Windows, build with MinGW (`g++`) or MSVC via CMake the same way.

## Commands

| Command | What it does |
|---|---|
| `gen-config` | Generate a WireGuard client `.conf` (validates keys + endpoint) |
| `validate-key <key>` | Check 44-char base64 WireGuard key format (exit 0/1) |
| `cidr <ip/prefix>` | Network, broadcast, netmask, first/last host, host count |
| `next-ip <net/prefix> [used...]` | Suggest the next free IP in a network |
| `check-config <file>` | Parse a `.conf`, report missing/invalid fields + warnings |
| `log-view <file> [--level error\|warn\|info] [--tail N]` | View/filter a log, with counts |
| `version` / `help` | Version / usage |

Exit codes: `0` ok, `1` invalid input or validation failed, `2` usage error.

### Examples

```bash
# Generate a client config (keys must be real 44-char base64 WireGuard keys)
./svp-tool gen-config --name phone --address 10.8.0.2/32 \
  --private-key <CLIENT_PRIVATE_KEY> --server-key <SERVER_PUBLIC_KEY> \
  --endpoint vpn.example.com:51820 --dns 1.1.1.1 \
  --allowed-ips 0.0.0.0/0 --keepalive 25 --mtu 1280 --out phone.conf

./svp-tool validate-key <KEY>          # -> valid WireGuard key format
./svp-tool cidr 10.8.0.2/24            # network/broadcast/hosts for the /24
./svp-tool next-ip 10.8.0.0/24 10.8.0.1 10.8.0.2   # -> 10.8.0.3
./svp-tool check-config phone.conf     # OK / errors + warnings
./svp-tool log-view agent.log --level error --tail 20
```

`gen-config` flags: `--name`, `--address`, `--dns`, `--private-key`,
`--server-key`, `--endpoint`, `--allowed-ips`, `--keepalive`, `--mtu`,
`--out`. Without `--out` the config is printed to stdout. Defaults:
DNS `1.1.1.1`, AllowedIPs `0.0.0.0/0`, keepalive `25`.

Never commit generated `.conf` files or private keys — the project
`.gitignore` already excludes `*.conf` and `*.key`.

## خلاصه فارسی

`svp-tool` نسخه C++ پنل **secure-vpn-panel** (نسخه 2.0.0) است: یک ابزار
خط فرمانی بومی با C++17، بدون هیچ کتابخانه خارجی و بدون کد شبکه. کارهایش:
ساختن فایل کانفیگ کلاینت وایرگارد (`gen-config`)، بررسی قالب کلید
(`validate-key`)، محاسبه شبکه و CIDR (`cidr`)، پیشنهاد IP آزاد بعدی
(`next-ip`)، بررسی فایل کانفیگ (`check-config`) و دیدن/فیلتر کردن لاگ‌ها
(`log-view`). ساخت با `make` یا CMake انجام می‌شود (دستورها بالا هستند).

⚠️ صادقانه: این ابزار سرور VPN نیست و هیچ تونلی نمی‌سازد؛ فقط فایل‌ها را
به‌صورت آفلاین تولید و بررسی می‌کند. برای VPN واقعی هنوز به سرور/VPS خودتان
با وایرگارد نیاز دارید.
