#!/usr/bin/env bash
# Build status.wasm from status.wat (preferred) or svp_wasm.c.
set -euo pipefail
cd "$(dirname "$0")"
if command -v wat2wasm >/dev/null 2>&1; then
  wat2wasm status.wat -o status.wasm
  echo "built status.wasm from status.wat (wat2wasm)"
elif command -v clang >/dev/null 2>&1; then
  clang --target=wasm32 -O2 -nostdlib \
    -Wl,--no-entry \
    -Wl,--export=version -Wl,--export=isValidPrefix \
    -Wl,--export=cidrHosts -Wl,--export=cidrNetwork \
    -Wl,--export=cidrBroadcast -Wl,--export=cidrContains \
    -Wl,--export=parseIpv4 -Wl,--export=base64EncodedLength \
    -Wl,--export=base64Encode -Wl,--export-memory \
    -o status.wasm svp_wasm.c
  echo "built status.wasm from svp_wasm.c (clang wasm32)"
else
  echo "error: need wat2wasm (wabt) or clang to build status.wasm" >&2
  exit 1
fi
