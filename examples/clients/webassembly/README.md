# WebAssembly — CIDR + subscription helpers

The Wasm artifact: a small module with the computations a browser
panel needs, plus a JS loader and demo page.

## Exports (`status.wat` / `svp_wasm.c`)

| Export | Purpose |
|---|---|
| `memory` | linear memory (input at ≥1024, output at ≥8192) |
| `version()` | module version (2) |
| `isValidPrefix(prefix)` | 1 if 0–32 |
| `cidrHosts(prefix)` | usable hosts (/24→254, /31→2, /32→1, invalid→-1) |
| `cidrNetwork(ip, prefix)` / `cidrBroadcast(ip, prefix)` | block bounds |
| `cidrContains(network, prefix, addr)` | 1/0, -1 on bad prefix |
| `parseIpv4(ptr, len)` | dotted quad → u32, -1 if malformed |
| `base64EncodedLength(len)` / `base64Encode(in, len, out)` | subscription-body encoding (plain `/sub/<token>` body) |

## Build & run

```bash
./build.sh        # wat2wasm status.wat, or clang --target=wasm32 svp_wasm.c
python3 -m http.server   # then open index.html via http://localhost:8000
```

Build `status.wasm` from `svp_wasm.c` / `status.wat` with `build.sh` (the binary is not committed; snapshot publishing is UTF-8-only). It was built and tested locally with
clang and verified in Node: CIDR vectors, IPv4 parsing, base64
against Node's encoder). `status.wat` is the hand-written source of
the same module; `build.sh` prefers `wat2wasm` when available.

`loader.js` exposes `cidrInfo(ip, prefix)` and
`encodeSubscription(links)`, and wires the demo page (CIDR
calculator, subscription encoder, agent health/status check). If the
`.wasm` cannot load, labelled JavaScript fallbacks run instead — the
page always says which engine produced a result. The agent token is
kept in memory only.
