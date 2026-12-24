;; Secure VPN Panel - WebAssembly example (hand-written WAT).
;;
;; Exports cidrHosts(prefix) -> i64: the number of usable host
;; addresses in an IPv4 CIDR block.
;;   /24 -> 254        /30 -> 2
;;   /31 -> 2          (point-to-point link, RFC 3021)
;;   /32 -> 1          (single host route)
;;   /0  -> 4294967294
;;   anything outside 0..32 -> -1
;;
;; Browsers cannot run .wat text directly; they need the binary .wasm.
;; Build it with the WebAssembly Binary Toolkit (wabt):
;;   wat2wasm status.wat -o status.wasm
;; A prebuilt status.wasm (hand-encoded to match this source and
;; verified in Node) is included so the page works out of the box.

(module
  (func (export "cidrHosts") (param $prefix i32) (result i64)
    ;; Reject prefixes outside 0..32.
    (if (i32.or
          (i32.lt_s (local.get $prefix) (i32.const 0))
          (i32.gt_s (local.get $prefix) (i32.const 32)))
      (then (return (i64.const -1))))
    ;; /32 is a single host.
    (if (i32.eq (local.get $prefix) (i32.const 32))
      (then (return (i64.const 1))))
    ;; /31 point-to-point: both addresses are usable (RFC 3021).
    (if (i32.eq (local.get $prefix) (i32.const 31))
      (then (return (i64.const 2))))
    ;; General case: 2^(32-prefix) - 2 (network + broadcast).
    (i64.sub
      (i64.shl
        (i64.const 1)
        (i64.extend_i32_u
          (i32.sub (i32.const 32) (local.get $prefix))))
      (i64.const 2)))

  (func (export "version") (result i32)
    (i32.const 1)))
