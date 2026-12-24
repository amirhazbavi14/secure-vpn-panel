;; Secure VPN Panel - WebAssembly module (hand-written WAT).
;;
;; Exports:
;;   memory                       linear memory (1 page)
;;   version() -> i32             module version (2)
;;   isValidPrefix(prefix) -> i32 1 if 0..32 else 0
;;   cidrHosts(prefix) -> i64     usable hosts: /24->254, /31->2
;;                                (RFC 3021), /32->1, /0->4294967294,
;;                                invalid prefix -> -1
;;   cidrNetwork(ip, prefix) -> i32    network address (0 if invalid)
;;   cidrBroadcast(ip, prefix) -> i32  broadcast address (0 if invalid)
;;   cidrContains(network, prefix, addr) -> i32
;;                                1 if addr is in the block, 0 if not,
;;                                -1 if prefix invalid
;;   parseIpv4(ptr, len) -> i64   dotted quad at ptr -> u32 value,
;;                                or -1 if malformed
;;   base64EncodedLength(len) -> i32   output length, -1 if len < 0
;;   base64Encode(inPtr, inLen, outPtr) -> i32
;;                                writes base64 (no newlines), returns
;;                                output length, -1 if inLen < 0.
;;                                This is the subscription-body helper:
;;                                encode the newline-joined share links
;;                                to get the plain /sub/<token> body.
;;
;; Memory layout: bytes 0..63 hold the base64 alphabet (reserved).
;; Callers should write input at >= 1024 and output at >= 8192
;; (loader.js does exactly that).
;;
;; Browsers cannot run .wat text directly; they need binary .wasm.
;; Build: ./build.sh   (wat2wasm if available, else clang from the
;; equivalent svp_wasm.c). A prebuilt status.wasm is included and
;; verified in Node (see README).

(module
  (memory (export "memory") 1)
  (data (i32.const 0)
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")

  (func (export "version") (result i32)
    (i32.const 2))

  (func (export "isValidPrefix") (param $prefix i32) (result i32)
    (i32.and
      (i32.ge_s (local.get $prefix) (i32.const 0))
      (i32.le_s (local.get $prefix) (i32.const 32))))

  (func $mask (param $prefix i32) (result i32)
    (if (result i32) (i32.eqz (local.get $prefix))
      (then (i32.const 0))
      (else
        (i32.shl (i32.const -1)
                 (i32.sub (i32.const 32) (local.get $prefix))))))

  (func (export "cidrHosts") (param $prefix i32) (result i64)
    (if (i32.or
          (i32.lt_s (local.get $prefix) (i32.const 0))
          (i32.gt_s (local.get $prefix) (i32.const 32)))
      (then (return (i64.const -1))))
    (if (i32.eq (local.get $prefix) (i32.const 32))
      (then (return (i64.const 1))))
    (if (i32.eq (local.get $prefix) (i32.const 31))
      (then (return (i64.const 2))))
    (i64.sub
      (i64.shl
        (i64.const 1)
        (i64.extend_i32_u
          (i32.sub (i32.const 32) (local.get $prefix))))
      (i64.const 2)))

  (func (export "cidrNetwork") (param $ip i32) (param $prefix i32)
        (result i32)
    (if (i32.eqz (call $isValidPrefixExport (local.get $prefix)))
      (then (return (i32.const 0))))
    (i32.and (local.get $ip) (call $mask (local.get $prefix))))

  ;; Internal alias so cidrNetwork can validate before its export twin
  ;; is referenced (WAT allows forward references; this keeps intent
  ;; explicit without duplicating the range check).
  (func $isValidPrefixExport (param $prefix i32) (result i32)
    (i32.and
      (i32.ge_s (local.get $prefix) (i32.const 0))
      (i32.le_s (local.get $prefix) (i32.const 32))))

  (func (export "cidrBroadcast") (param $ip i32) (param $prefix i32)
        (result i32)
    (if (i32.eqz (call $isValidPrefixExport (local.get $prefix)))
      (then (return (i32.const 0))))
    (i32.or
      (i32.and (local.get $ip) (call $mask (local.get $prefix)))
      (i32.xor (call $mask (local.get $prefix)) (i32.const -1))))

  (func (export "cidrContains")
        (param $network i32) (param $prefix i32) (param $addr i32)
        (result i32)
    (if (i32.eqz (call $isValidPrefixExport (local.get $prefix)))
      (then (return (i32.const -1))))
    (i32.eq
      (i32.and (local.get $network) (call $mask (local.get $prefix)))
      (i32.and (local.get $addr) (call $mask (local.get $prefix)))))

  (func (export "parseIpv4") (param $ptr i32) (param $len i32)
        (result i64)
    (local $i i32) (local $octet i32) (local $digits i32)
    (local $parts i32) (local $result i64) (local $c i32)
    (block $done
      (loop $loop
        (br_if $done (i32.ge_u (local.get $i) (local.get $len)))
        (local.set $c
          (i32.load8_u (i32.add (local.get $ptr) (local.get $i))))
        (if (i32.eq (local.get $c) (i32.const 46)) ;; '.'
          (then
            (if (i32.or (i32.eqz (local.get $digits))
                        (i32.gt_u (local.get $octet) (i32.const 255)))
              (then (return (i64.const -1))))
            (local.set $result
              (i64.or (i64.shl (local.get $result) (i64.const 8))
                      (i64.extend_i32_u (local.get $octet))))
            (local.set $parts (i32.add (local.get $parts) (i32.const 1)))
            (local.set $octet (i32.const 0))
            (local.set $digits (i32.const 0)))
          (else
            (if (i32.or (i32.lt_u (local.get $c) (i32.const 48))
                        (i32.gt_u (local.get $c) (i32.const 57)))
              (then (return (i64.const -1))))
            (local.set $octet
              (i32.add (i32.mul (local.get $octet) (i32.const 10))
                       (i32.sub (local.get $c) (i32.const 48))))
            (local.set $digits
              (i32.add (local.get $digits) (i32.const 1)))))
        (local.set $i (i32.add (local.get $i) (i32.const 1)))
        (br $loop)))
    (if (i32.or
          (i32.ne (local.get $parts) (i32.const 3))
          (i32.or (i32.eqz (local.get $digits))
                  (i32.gt_u (local.get $octet) (i32.const 255))))
      (then (return (i64.const -1))))
    (i64.or (i64.shl (local.get $result) (i64.const 8))
            (i64.extend_i32_u (local.get $octet))))

  (func (export "base64EncodedLength") (param $len i32) (result i32)
    (if (i32.lt_s (local.get $len) (i32.const 0))
      (then (return (i32.const -1))))
    (i32.mul
      (i32.div_u (i32.add (local.get $len) (i32.const 2)) (i32.const 3))
      (i32.const 4)))

  (func (export "base64Encode")
        (param $in i32) (param $len i32) (param $out i32) (result i32)
    (local $i i32) (local $pos i32)
    (local $b1 i32) (local $b2 i32) (local $b3 i32)
    (if (i32.lt_s (local.get $len) (i32.const 0))
      (then (return (i32.const -1))))
    (block $done
      (loop $loop
        (br_if $done (i32.ge_u (local.get $i) (local.get $len)))
        (local.set $b1
          (i32.load8_u (i32.add (local.get $in) (local.get $i))))
        (local.set $b2 (i32.const 0))
        (local.set $b3 (i32.const 0))
        (if (i32.lt_u (i32.add (local.get $i) (i32.const 1))
                      (local.get $len))
          (then (local.set $b2
            (i32.load8_u
              (i32.add (local.get $in)
                       (i32.add (local.get $i) (i32.const 1)))))))
        (if (i32.lt_u (i32.add (local.get $i) (i32.const 2))
                      (local.get $len))
          (then (local.set $b3
            (i32.load8_u
              (i32.add (local.get $in)
                       (i32.add (local.get $i) (i32.const 2)))))))
        ;; out[pos] = alphabet[b1 >> 2]
        (i32.store8 (i32.add (local.get $out) (local.get $pos))
          (i32.load8_u (i32.shr_u (local.get $b1) (i32.const 2))))
        ;; out[pos+1] = alphabet[((b1 & 3) << 4) | (b2 >> 4)]
        (i32.store8
          (i32.add (local.get $out) (i32.add (local.get $pos) (i32.const 1)))
          (i32.load8_u
            (i32.or (i32.shl (i32.and (local.get $b1) (i32.const 3))
                             (i32.const 4))
                    (i32.shr_u (local.get $b2) (i32.const 4)))))
        ;; out[pos+2] = alphabet[((b2 & 15) << 2) | (b3 >> 6)] or '='
        (if (i32.lt_u (i32.add (local.get $i) (i32.const 1))
                      (local.get $len))
          (then
            (i32.store8
              (i32.add (local.get $out)
                       (i32.add (local.get $pos) (i32.const 2)))
              (i32.load8_u
                (i32.or (i32.shl (i32.and (local.get $b2) (i32.const 15))
                                 (i32.const 2))
                        (i32.shr_u (local.get $b3) (i32.const 6))))))
          (else
            (i32.store8
              (i32.add (local.get $out)
                       (i32.add (local.get $pos) (i32.const 2)))
              (i32.const 61)))) ;; '='
        ;; out[pos+3] = alphabet[b3 & 63] or '='
        (if (i32.lt_u (i32.add (local.get $i) (i32.const 2))
                      (local.get $len))
          (then
            (i32.store8
              (i32.add (local.get $out)
                       (i32.add (local.get $pos) (i32.const 3)))
              (i32.load8_u (i32.and (local.get $b3) (i32.const 63)))))
          (else
            (i32.store8
              (i32.add (local.get $out)
                       (i32.add (local.get $pos) (i32.const 3)))
              (i32.const 61))))
        (local.set $i (i32.add (local.get $i) (i32.const 3)))
        (local.set $pos (i32.add (local.get $pos) (i32.const 4)))
        (br $loop)))
    (local.get $pos)))
