# API client examples — all 40 languages

Every language from [docs/programming-languages.md](../../docs/programming-languages.md)
has a real, runnable example here: most call the agent API
(`GET /api/health` + `GET /api/status` with `Authorization: Bearer $SVP_AGENT_TOKEN`,
base URL `$SVP_AGENT_URL`, default `http://127.0.0.1:8787`); where HTTP is
impractical (Assembly, SQL, Solidity, Fortran, WebAssembly, HTML/CSS) the
example is the closest real artifact (raw-syscall client, schema+queries,
server-registry contract, config validator, Wasm CIDR module, status page).

Set the env vars first, then follow each folder's README:

```bash
export SVP_AGENT_URL=https://vpn.example.com
export SVP_AGENT_TOKEN=your-token
```

| # | Language folder |
|---|---|
| 1 | [assembly](assembly/README.md) |
| 2 | [bash](bash/README.md) |
| 3 | [c](c/README.md) |
| 4 | [clojure](clojure/README.md) |
| 5 | [cpp](cpp/README.md) |
| 6 | [crystal](crystal/README.md) |
| 7 | [csharp](csharp/README.md) |
| 8 | [dart](dart/README.md) |
| 9 | [delphi](delphi/README.md) |
| 10 | [elixir](elixir/README.md) |
| 11 | [erlang](erlang/README.md) |
| 12 | [fortran](fortran/README.md) |
| 13 | [fsharp](fsharp/README.md) |
| 14 | [go](go/README.md) |
| 15 | [groovy](groovy/README.md) |
| 16 | [haskell](haskell/README.md) |
| 17 | [html-css](html-css/README.md) |
| 18 | [java](java/README.md) |
| 19 | [javascript](javascript/README.md) |
| 20 | [julia](julia/README.md) |
| 21 | [kotlin](kotlin/README.md) |
| 22 | [lua](lua/README.md) |
| 23 | [matlab](matlab/README.md) |
| 24 | [nim](nim/README.md) |
| 25 | [objective-c](objective-c/README.md) |
| 26 | [perl](perl/README.md) |
| 27 | [php](php/README.md) |
| 28 | [powershell](powershell/README.md) |
| 29 | [python](python/README.md) |
| 30 | [r](r/README.md) |
| 31 | [ruby](ruby/README.md) |
| 32 | [rust](rust/README.md) |
| 33 | [scala](scala/README.md) |
| 34 | [solidity](solidity/README.md) |
| 35 | [sql](sql/README.md) |
| 36 | [swift](swift/README.md) |
| 37 | [typescript](typescript/README.md) |
| 38 | [visual-basic](visual-basic/README.md) |
| 39 | [webassembly](webassembly/README.md) |
| 40 | [zig](zig/README.md) |

Full editions (not just examples): web panel (JavaScript/HTML/CSS),
`backend/` Python agent, `backend-node/` Node agent, `php/` PHP panel,
`csharp/` C# CLI, `cpp/` C++ helper.
