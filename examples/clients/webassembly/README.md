# WebAssembly example

A hand-written WebAssembly text module (`status.wat`) exporting
`cidrHosts(prefix)`: usable host addresses in an IPv4 CIDR block
(`/24` -> 254, `/31` -> 2 per RFC 3021, `/32` -> 1, invalid -> -1).
`index.html` + `loader.js` instantiate it in the browser and also
fetch the agent's `GET /api/health` (and `/api/status` with a token) -
plain `fetch`, because WebAssembly has no networking of its own.

## Honest notes on .wat vs .wasm

Browsers cannot run `.wat` text; they need the binary `.wasm`. Two
ways that is handled here:

1. A prebuilt `status.wasm` is included. It was hand-encoded to match
   `status.wat` exactly and verified by instantiating it in Node and
   checking `/0`, `/24`, `/31`, `/32` and an invalid prefix.
2. To rebuild it yourself (optional), install the WebAssembly Binary
   Toolkit (wabt) and run:

   ```sh
   wat2wasm status.wat -o status.wasm
   ```

If `status.wasm` is missing or cannot be fetched, the page shows that
build command and uses a clearly-labelled JavaScript fallback for the
calculation - it never pretends the fallback is WebAssembly.

## Run

Serve over HTTP (browsers will not fetch `.wasm` from `file://`):

```sh
cd examples/clients/webassembly
python3 -m http.server 8080
# open http://127.0.0.1:8080
```

The loader first tries `WebAssembly.instantiateStreaming` (needs the
server to send `Content-Type: application/wasm`; Python's http.server
does on recent versions) and falls back to buffered instantiation,
which works with any MIME type. For the agent check, the usual CORS
rules apply - see `../html-css/README.md`.

`loader.js` was syntax-checked with `node --check`, and the included
`status.wasm` was instantiated and tested in Node, when this example
was written. The page was not run against a live agent here.
