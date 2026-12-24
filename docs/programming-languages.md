# 💻 40 programming languages

Secure VPN Panel is multi-stack. This page lists **40 programming
languages**, what each is used for in or around this project, and its
honest status. **All 40 have real code in this repo**: full editions
for JavaScript/HTML/CSS (web panel), Python and Node.js (agents), PHP
(hosting panel), C# (CLI) and C++ (native helper), and in
[`examples/clients/`](../examples/clients/README.md) a **complete
client** for every HTTP-capable language — full CLI: `health`,
`status`, `peers`, `logs`, `add-peer`, `remove-peer`,
`sub <token> [plain|clash|singbox]`, `--help`, with
`SVP_AGENT_URL`/`SVP_AGENT_TOKEN` — or, where HTTP is impractical,
the closest real artifact (Assembly GET client, SQL schema+queries,
Solidity registry, Fortran offline tools, MATLAB client+tools,
WebAssembly module, HTML/CSS console page). Clients/artifacts are
not 40 full panels, and the table says which is which.

| Status | Meaning |
|---|---|
| ✅ | Full edition implemented in this repo (plus its client) |
| 🟢 | Complete client or artifact in `examples/clients/<language>/` |

**Tested** is honest about verification during the v2.1.0 pass:
✅ = compiled/run against a live agent (or sqlite3/Node for
artifacts) in that environment; ◐ = syntax-checked only;
— = no toolchain was available there, so the code is written to
the language's standard library but uncompiled. It is not a claim
that uncompiled clients are broken — run the folder README's
command to verify on a machine with the toolchain.

| # | Language | Used for | Status | Tested |
|---|---|---|---|---|
| 1 | [JavaScript](../examples/clients/javascript/README.md) | Web panel (`assets/app.js`) + Node.js agent (`backend-node/`) | ✅ full edition + complete client | ✅ run vs agent |
| 2 | [TypeScript](../examples/clients/typescript/README.md) | Typed client (Bun/Deno/tsc); typed panel/agent for larger deployments | 🟢 complete client | ✅ run vs agent (Bun) |
| 3 | [Python](../examples/clients/python/README.md) | VPS backend agent (`backend/agent.py`, stdlib only) | ✅ full edition + complete client | ✅ run vs agent |
| 4 | [PHP](../examples/clients/php/README.md) | Shared-hosting panel edition (`php/`, login + CRUD) | ✅ full edition + complete client | — no toolchain here |
| 5 | [C#](../examples/clients/csharp/README.md) | .NET CLI client for the agent API (`csharp/`) | ✅ full edition + complete client | — no toolchain here |
| 6 | [C++](../examples/clients/cpp/README.md) | Native `svp-tool` helper: config/CIDR/log tools (`cpp/`) | ✅ full edition + complete client | ✅ compiled + run vs agent |
| 7 | [C](../examples/clients/c/README.md) | Low-level WireGuard tooling / embedded routers | 🟢 complete client | ✅ compiled + run vs agent |
| 8 | [Java](../examples/clients/java/README.md) | JVM API client; backend/Android candidate | 🟢 complete client | — no toolchain here |
| 9 | [Kotlin](../examples/clients/kotlin/README.md) | JVM/Android API client | 🟢 complete client | — no toolchain here |
| 10 | [Swift](../examples/clients/swift/README.md) | iOS/macOS API client | 🟢 complete client | — no toolchain here |
| 11 | [Go](../examples/clients/go/README.md) | Fast single-binary agent candidate | 🟢 complete client | — no toolchain here |
| 12 | [Rust](../examples/clients/rust/README.md) | Std-only native client | 🟢 complete client | — no toolchain here |
| 13 | [Ruby](../examples/clients/ruby/README.md) | Admin scripts / automation | 🟢 complete client | — no toolchain here |
| 14 | [Dart](../examples/clients/dart/README.md) | Flutter cross-platform candidate | 🟢 complete client | — no toolchain here |
| 15 | [Scala](../examples/clients/scala/README.md) | JVM backend alternative | 🟢 complete client | — no toolchain here |
| 16 | [Perl](../examples/clients/perl/README.md) | Legacy server admin scripts | 🟢 complete client | ✅ run vs agent |
| 17 | [Lua](../examples/clients/lua/README.md) | OpenWrt router scripting (LuaSocket) | 🟢 complete client | — no toolchain here |
| 18 | [R](../examples/clients/r/README.md) | Traffic statistics / reports + API client | 🟢 complete client | — no toolchain here |
| 19 | [Julia](../examples/clients/julia/README.md) | Traffic forecasting + API client | 🟢 complete client | — no toolchain here |
| 20 | [Haskell](../examples/clients/haskell/README.md) | Config validation / API client (via curl) | 🟢 complete client | — no toolchain here |
| 21 | [Elixir](../examples/clients/elixir/README.md) | High-concurrency agent candidate | 🟢 complete client | — no toolchain here |
| 22 | [Erlang](../examples/clients/erlang/README.md) | Telecom-grade tunnel supervision candidate | 🟢 complete client | — no toolchain here |
| 23 | [Clojure](../examples/clients/clojure/README.md) | JVM data tooling | 🟢 complete client | — no toolchain here |
| 24 | [F#](../examples/clients/fsharp/README.md) | .NET functional CLI variant | 🟢 complete client | — no toolchain here |
| 25 | [Visual Basic .NET](../examples/clients/visual-basic/README.md) | Windows admin variant | 🟢 complete client | — no toolchain here |
| 26 | [Objective-C](../examples/clients/objective-c/README.md) | Legacy Apple platform support | 🟢 complete client | — no toolchain here |
| 27 | [Assembly](../examples/clients/assembly/README.md) | Raw-syscall GET client (x86-64 Linux, no libc) | 🟢 artifact: GET client | ✅ built + run vs agent |
| 28 | [SQL](../examples/clients/sql/README.md) | Optional database storage (SQLite schema + queries) | 🟢 artifact: schema + queries | ✅ run in sqlite3 |
| 29 | [Bash/Shell](../examples/clients/bash/README.md) | Install scripts + API client (curl) | ✅ install scripts + complete client | ✅ run vs agent |
| 30 | [PowerShell](../examples/clients/powershell/README.md) | Windows client setup / API client | 🟢 complete client | — no toolchain here |
| 31 | [MATLAB](../examples/clients/matlab/README.md) | Network modelling, config/subscription tools + API client | 🟢 complete client + tools | — no toolchain here |
| 32 | [Groovy](../examples/clients/groovy/README.md) | JVM build automation / API client | 🟢 complete client | — no toolchain here |
| 33 | [Crystal](../examples/clients/crystal/README.md) | Fast compiled agent candidate | 🟢 complete client | — no toolchain here |
| 34 | [Nim](../examples/clients/nim/README.md) | Small native helper candidate | 🟢 complete client | — no toolchain here |
| 35 | [Zig](../examples/clients/zig/README.md) | Tiny static helper candidate | 🟢 complete client | — no toolchain here |
| 36 | [Solidity](../examples/clients/solidity/README.md) | On-chain server/user/subscription registry (not a VPN itself) | 🟢 artifact: registry contract | — no toolchain here |
| 37 | [HTML/CSS](../examples/clients/html-css/README.md) | Web panel UI (`index.html`, `assets/style.css`) + agent console page | ✅ full edition + console page | ◐ inline JS syntax-checked |
| 38 | [WebAssembly](../examples/clients/webassembly/README.md) | In-browser CIDR/base64 helpers for the panel | 🟢 artifact: Wasm module + loader | ✅ .wasm run in Node (WAT uncompiled: no wat2wasm) |
| 39 | [Delphi/Pascal](../examples/clients/delphi/README.md) | Legacy Windows variant (FPC/Delphi HTTP client) | 🟢 complete client | — no toolchain here |
| 40 | [Fortran](../examples/clients/fortran/README.md) | Offline config validator + subscription builder | 🟢 artifact: offline tools | — no toolchain here |

## خلاصه فارسی

این پروژه چندنسخه‌ای است: پنل وب با JavaScript، ایجنت سرور با Python و
Node.js، نسخه هاست با PHP، ابزار خط فرمان با C# و ابزار بومی با C++.
برای هر ۴۰ زبان برنامه‌نویسی در پوشه examples/clients یک کلاینت کامل
(health/status/peers/logs/add-peer/remove-peer/sub) یا نزدیک‌ترین
خروجی واقعی (اسمبلی، SQL، سالیدیتی، فرترن، وب‌اسمبلی و…) هست؛
نسخه‌های کامل همان‌های بالا هستند و بقیه کلاینت کامل‌اند، نه پنل کامل.
ستون Tested صادقانه می‌گوید کدام‌ها در محیط توسعه واقعاً اجرا و تست
شده‌اند و کدام‌ها به‌خاطر نبودن کامپایلر آن زبان تست نشده‌اند.
