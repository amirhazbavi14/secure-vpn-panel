# API clients — all 40 programming languages

Every language from [docs/programming-languages.md](../../docs/programming-languages.md)
has a **complete client** here — not a thin health-check example.
HTTP-capable languages implement the full CLI:

```
health | status | peers | logs
add-peer <pubkey> <allowed-ips> [name]
remove-peer <pubkey>
sub <token> [plain|clash|singbox]
--help
```

with `SVP_AGENT_URL` (default `http://127.0.0.1:8787`) and
`SVP_AGENT_TOKEN` (Bearer token for `/api/*` except public
`health`; never printed), clear errors, and exit codes
`0` ok / `1` request-or-HTTP failure / `2` usage error.
Standard library only where the language allows it; each
folder's README states the honest exceptions (LuaSocket for
Lua, curl for Haskell, plain-HTTP-only raw sockets for
C/C++/Rust/Assembly).

Where HTTP is impractical, the folder is the closest real
artifact instead: Assembly (raw-syscall GET client), SQL
(schema + queries), Solidity (registry contract), Fortran
(config validator + subscription builder), MATLAB (client +
config/subscription functions), WebAssembly (CIDR/base64
module + JS loader), HTML/CSS (agent console page).

```bash
export SVP_AGENT_URL=https://vpn.example.com
export SVP_AGENT_TOKEN=<agent token>
```

The **Tested** column is honest about this repo's CI-less
verification: ✅ means compiled/run against a live agent (or
sqlite3/Node for artifacts) during the v2.1.0 pass; — means
no toolchain was available in that environment, so the code
is written to the language's standard library but uncompiled.

| # | Language | Type | Tested |
|---|---|---|---|
| 1 | [Assembly](assembly/README.md) | raw-syscall GET client (artifact) | ✅ built + run vs agent |
| 2 | [Bash](bash/README.md) | complete client | ✅ run vs agent |
| 3 | [C](c/README.md) | complete client | ✅ compiled + run vs agent |
| 4 | [Clojure](clojure/README.md) | complete client | — no toolchain here |
| 5 | [C++](cpp/README.md) | complete client | ✅ compiled + run vs agent |
| 6 | [Crystal](crystal/README.md) | complete client | — no toolchain here |
| 7 | [C#](csharp/README.md) | complete client | — no toolchain here |
| 8 | [Dart](dart/README.md) | complete client | — no toolchain here |
| 9 | [Delphi/Pascal](delphi/README.md) | complete client | — no toolchain here |
| 10 | [Elixir](elixir/README.md) | complete client | — no toolchain here |
| 11 | [Erlang](erlang/README.md) | complete client | — no toolchain here |
| 12 | [Fortran](fortran/README.md) | config/subscription tools (artifact) | — no toolchain here |
| 13 | [F#](fsharp/README.md) | complete client | — no toolchain here |
| 14 | [Go](go/README.md) | complete client | — no toolchain here |
| 15 | [Groovy](groovy/README.md) | complete client | — no toolchain here |
| 16 | [Haskell](haskell/README.md) | complete client (via curl) | — no toolchain here |
| 17 | [HTML/CSS](html-css/README.md) | agent console page (artifact) | ◐ inline JS syntax-checked |
| 18 | [Java](java/README.md) | complete client | — no toolchain here |
| 19 | [JavaScript](javascript/README.md) | complete client | ✅ run vs agent |
| 20 | [Julia](julia/README.md) | complete client | — no toolchain here |
| 21 | [Kotlin](kotlin/README.md) | complete client | — no toolchain here |
| 22 | [Lua](lua/README.md) | complete client (LuaSocket) | — no toolchain here |
| 23 | [MATLAB](matlab/README.md) | complete client + config/sub tools | — no toolchain here |
| 24 | [Nim](nim/README.md) | complete client | — no toolchain here |
| 25 | [Objective-C](objective-c/README.md) | complete client | — no toolchain here |
| 26 | [Perl](perl/README.md) | complete client | ✅ run vs agent |
| 27 | [PHP](php/README.md) | complete client | — no toolchain here |
| 28 | [PowerShell](powershell/README.md) | complete client | — no toolchain here |
| 29 | [Python](python/README.md) | complete client | ✅ run vs agent |
| 30 | [R](r/README.md) | complete client | — no toolchain here |
| 31 | [Ruby](ruby/README.md) | complete client | — no toolchain here |
| 32 | [Rust](rust/README.md) | complete client | — no toolchain here |
| 33 | [Scala](scala/README.md) | complete client | — no toolchain here |
| 34 | [Solidity](solidity/README.md) | registry contract (artifact) | — no toolchain here |
| 35 | [SQL](sql/README.md) | schema + queries (artifact) | ✅ run in sqlite3 |
| 36 | [Swift](swift/README.md) | complete client | — no toolchain here |
| 37 | [TypeScript](typescript/README.md) | complete client | ✅ run vs agent (Bun) |
| 38 | [Visual Basic .NET](visual-basic/README.md) | complete client | — no toolchain here |
| 39 | [WebAssembly](webassembly/README.md) | CIDR/base64 module + loader (artifact) | ✅ .wasm run in Node (WAT uncompiled: no wat2wasm) |
| 40 | [Zig](zig/README.md) | complete client | — no toolchain here |

Full editions (not just clients): web panel (JavaScript/HTML/CSS),
`backend/` Python agent, `backend-node/` Node agent, `php/` PHP
panel, `csharp/` C# CLI, `cpp/` C++ helper.
