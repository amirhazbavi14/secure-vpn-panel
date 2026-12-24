# 💻 40 programming languages

Secure VPN Panel is multi-stack. This page lists **40 programming
languages**, what each is used for in or around this project, and its
honest status. **All 40 now have real code in this repo**: full editions
for JavaScript/HTML/CSS (web panel), Python and Node.js (agents), PHP
(hosting panel), C# (CLI) and C++ (native helper), and a runnable
client/example for every other language in
[`examples/clients/`](../examples/clients/README.md). Examples are clients
or helpers — they are not 40 full panels.

| Status | Meaning |
|---|---|
| ✅ | Implemented in this repo |
| 🟡 | Runnable client/example in `examples/clients/` |
| 📅 | Planned full edition (example exists) |

| # | Language | Used for | Status |
|---|---|---|---|
| 1 | JavaScript | Web panel (`assets/app.js`) + Node.js agent (`backend-node/`) | ✅ |
| 2 | TypeScript | Typed edition of panel/agent for larger deployments | 🟡 example |
| 3 | Python | VPS backend agent (`backend/agent.py`, stdlib only) | ✅ |
| 4 | PHP | Shared-hosting panel edition (`php/`, login + CRUD) | ✅ |
| 5 | C# | .NET CLI client for the agent API (`csharp/`) | ✅ |
| 6 | C++ | Native `svp-tool` helper: config/CIDR/log tools (`cpp/`) | ✅ |
| 7 | C | Low-level WireGuard tooling / embedded routers | 🟡 example |
| 8 | Java | API client example (`examples/clients/Status.java`) | 🟡 |
| 9 | Kotlin | API client example; future Android app (`examples/clients/Status.kt`) | 🟡 |
| 10 | Swift | Future iOS/macOS app | 🟡 example |
| 11 | Go | API client example; fast single-binary agent candidate (`examples/clients/status.go`) | 🟡 |
| 12 | Rust | API client example, std-only (`examples/clients/status.rs`) | 🟡 |
| 13 | Ruby | Admin scripts / automation examples | 🟡 example |
| 14 | Dart | Future Flutter cross-platform app | 🟡 example |
| 15 | Scala | JVM backend alternative | 🟡 example |
| 16 | Perl | Legacy server admin scripts | 🟡 example |
| 17 | Lua | OpenWrt router scripting | 🟡 example |
| 18 | R | Traffic statistics / reports | 🟡 example |
| 19 | Julia | Traffic forecasting experiments | 🟡 example |
| 20 | Haskell | Config validation experiments | 🟡 example |
| 21 | Elixir | High-concurrency agent candidate | 🟡 example |
| 22 | Erlang | Telecom-grade tunnel supervision | 🟡 example |
| 23 | Clojure | JVM data tooling | 🟡 example |
| 24 | F# | .NET functional CLI variant | 🟡 example |
| 25 | Visual Basic .NET | Windows admin GUI variant | 🟡 example |
| 26 | Objective-C | Legacy Apple platform support | 🟡 example |
| 27 | Assembly | Performance-critical crypto notes only | 🟡 example |
| 28 | SQL | Optional database storage for PHP/backend (SQLite/MySQL) | 🟡 |
| 29 | Bash/Shell | Install scripts (`examples/install-agent.sh`, `install-wireguard.sh`) | ✅ |
| 30 | PowerShell | Windows client setup scripts | 🟡 example |
| 31 | MATLAB | Network modelling / reports | 🟡 example |
| 32 | Groovy | JVM build automation | 🟡 example |
| 33 | Crystal | Fast compiled agent candidate | 🟡 example |
| 34 | Nim | Small native helper candidate | 🟡 example |
| 35 | Zig | Tiny static helper candidate | 🟡 example |
| 36 | Solidity | Not needed for a VPN panel; listed for completeness | 🟡 example |
| 37 | HTML/CSS | Web panel UI (`index.html`, `assets/style.css`) | ✅ |
| 38 | WebAssembly | Future in-browser crypto acceleration | 🟡 example |
| 39 | Delphi/Pascal | Legacy Windows GUI variant | 🟡 example |
| 40 | Fortran | Not needed; listed for completeness | 🟡 example |

## خلاصه فارسی

این پروژه چندنسخه‌ای است: پنل وب با JavaScript، ایجنت سرور با Python و
Node.js، نسخه هاست با PHP، ابزار خط فرمان با C# و ابزار بومی با C++.
برای هر ۴۰ زبان کد واقعی در پوشه examples/clients هست؛ نسخه‌های کامل
همان شش‌تای بالا هستند و بقیه کلاینت/مثال اجرایی‌اند، نه پنل کامل.
