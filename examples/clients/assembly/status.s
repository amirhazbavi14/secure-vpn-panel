# Secure VPN Panel - x86-64 Linux assembly client (raw syscalls, no libc).
#
# Subcommands:
#   ./status health              GET /api/health (public)
#   ./status status              GET /api/status   (Bearer token)
#   ./status peers               GET /api/peers    (Bearer token)
#   ./status logs                GET /api/logs     (Bearer token)
#   ./status sub <token> [plain|clash|singbox]
#                                GET /sub/<token>?format=...
#   ./status --help
#
# Environment (read directly from the initial stack, no libc getenv):
#   SVP_AGENT_URL    http://<ipv4>[:port]  (default http://127.0.0.1:8787)
#                    Dotted-quad IPv4 only: there is no DNS resolver and
#                    no TLS in raw syscalls, so https:// and hostnames
#                    are rejected with an error instead of guessed at.
#                    A path prefix is not supported.
#   SVP_AGENT_TOKEN  Bearer token for status/peers/logs (never printed).
#
# The raw HTTP response (status line, headers, body) is printed to
# stdout. Exit: 0 on HTTP 2xx, 1 on network/HTTP failure, 2 on usage
# error (unknown command, missing token, bad format/URL).
# add-peer/remove-peer are intentionally not implemented here: they
# need JSON body construction + Content-Length, which the other 39
# clients do; this artifact covers every GET route of the agent.
#
# Build:  as status.s -o status.o && ld status.o -o status
# Run:    SVP_AGENT_TOKEN=<token> ./status status

    .global _start
    .text

# ------------------------------------------------------------------
# Helpers. Syscalls clobber %rcx/%r11; helpers document their clobbers.
# ------------------------------------------------------------------

# streq: %rsi, %rdi = NUL-terminated strings -> %rax = 1 if equal.
# Clobbers %rcx, %rdx.
streq:
    xor     %rcx, %rcx
1:  movzbq  (%rsi,%rcx), %rax
    movzbq  (%rdi,%rcx), %rdx
    cmp     %rdx, %rax
    jne     2f
    test    %rax, %rax
    jz      3f
    inc     %rcx
    jmp     1b
2:  xor     %rax, %rax
    ret
3:  mov     $1, %rax
    ret

# starts_with: %rsi = string, %rdi = prefix -> %rax = 1 if prefixed.
# Clobbers %rcx, %rdx. Preserves %rsi/%rdi.
starts_with:
    xor     %rcx, %rcx
1:  movzbq  (%rdi,%rcx), %rdx
    test    %rdx, %rdx
    jz      3f
    movzbq  (%rsi,%rcx), %rax
    cmp     %rdx, %rax
    jne     2f
    inc     %rcx
    jmp     1b
2:  xor     %rax, %rax
    ret
3:  mov     $1, %rax
    ret

# strlen: %rsi = string -> %rax = length. Clobbers nothing else.
strlen_:
    xor     %rax, %rax
1:  cmpb    $0, (%rsi,%rax)
    je      2f
    inc     %rax
    jmp     1b
2:  ret

# append_cstr: append NUL-terminated %rsi at cursor %r14, advance %r14.
# Clobbers %rax, %rsi.
append_cstr:
1:  movzbq  (%rsi), %rax
    test    %rax, %rax
    jz      2f
    mov     %al, (%r14)
    inc     %rsi
    inc     %r14
    jmp     1b
2:  ret

# append_decimal: append %rax as unsigned decimal at %r14.
# Clobbers %rax, %rcx, %rdx, %rsi.
append_decimal:
    sub     $32, %rsp
    lea     32(%rsp), %rsi      # build digits backwards from buffer end
    mov     $10, %rcx
    test    %rax, %rax
    jnz     1f
    dec     %rsi
    movb    $'0', (%rsi)
    jmp     3f
1:  test    %rax, %rax
    jz      3f
    xor     %rdx, %rdx
    div     %rcx                # %rax = quot, %rdx = rem
    add     $'0', %dl
    dec     %rsi
    mov     %dl, (%rsi)
    jmp     1b
3:  lea     32(%rsp), %rcx
4:  cmp     %rcx, %rsi
    jae     5f
    movzbq  (%rsi), %rax
    mov     %al, (%r14)
    inc     %rsi
    inc     %r14
    jmp     4b
5:  add     $32, %rsp
    ret

# parse_number: %rsi = digits -> %rax = value, %rsi advanced,
# %rdx = digit count. Clobbers %rcx.
parse_number:
    xor     %rax, %rax
    xor     %rdx, %rdx
1:  movzbq  (%rsi), %rcx
    cmp     $'0', %rcx
    jb      2f
    cmp     $'9', %rcx
    ja      2f
    imul    $10, %rax
    sub     $'0', %rcx
    add     %rcx, %rax
    inc     %rsi
    inc     %rdx
    jmp     1b
2:  ret

# print_cstr: %rsi = string, %rdi = fd. Clobbers %rax, %rdx, %rsi.
print_cstr:
    push    %rdi
    call    strlen_
    mov     %rax, %rdx
    pop     %rdi
    mov     $1, %rax            # SYS_write
    syscall
    ret

# exit_with: %rdi = code. Never returns.
exit_with:
    mov     $60, %rax           # SYS_exit
    syscall

usage_error:
    lea     usage(%rip), %rsi
    mov     $2, %rdi
    call    print_cstr
    mov     $2, %rdi
    jmp     exit_with

# ------------------------------------------------------------------
_start:
    mov     (%rsp), %r12        # argc
    lea     8(%rsp), %rbx       # argv[]
    lea     16(%rsp,%r12,8), %rbp   # envp[] (after argv[argc] = NULL)

    # Defaults: 127.0.0.1:8787 (sockaddr/port_val in .data).
    # Scan envp for SVP_AGENT_TOKEN= and SVP_AGENT_URL=.
    mov     %rbp, %r15
env_loop:
    mov     (%r15), %rsi
    test    %rsi, %rsi
    jz      env_done
    lea     env_token(%rip), %rdi
    call    starts_with
    test    %rax, %rax
    jz      1f
    mov     (%r15), %rax
    add     $16, %rax           # strlen("SVP_AGENT_TOKEN=")
    mov     %rax, token_ptr(%rip)
    jmp     2f
1:  mov     (%r15), %rsi
    lea     env_url(%rip), %rdi
    call    starts_with
    test    %rax, %rax
    jz      2f
    mov     (%r15), %rax
    add     $14, %rax           # strlen("SVP_AGENT_URL=")
    mov     %rax, url_ptr(%rip)
2:  add     $8, %r15
    jmp     env_loop
env_done:

    # Parse SVP_AGENT_URL if set: http://A.B.C.D[:port][/]
    mov     url_ptr(%rip), %rsi
    test    %rsi, %rsi
    jz      url_done
    cmpb    $0, (%rsi)
    je      url_done
    lea     scheme_http(%rip), %rdi
    call    starts_with
    test    %rax, %rax
    jz      bad_url
    add     $7, %rsi            # skip "http://"
    lea     sockaddr(%rip), %r15
    xor     %r13, %r13          # octet index 0..3
octet_loop:
    call    parse_number
    test    %rdx, %rdx
    jz      bad_url
    cmp     $255, %rax
    ja      bad_url
    mov     %al, 4(%r15,%r13)   # sin_addr byte
    inc     %r13
    cmp     $4, %r13
    je      octets_done
    cmpb    $'.', (%rsi)
    jne     bad_url
    inc     %rsi
    jmp     octet_loop
octets_done:
    cmpb    $':', (%rsi)
    jne     url_tail
    inc     %rsi
    call    parse_number
    test    %rdx, %rdx
    jz      bad_url
    cmp     $65535, %rax
    ja      bad_url
    test    %rax, %rax
    jz      bad_url
    mov     %rax, port_val(%rip)
    mov     %rax, %rcx
    shr     $8, %rcx
    mov     %cl, 2(%r15)        # sin_port, network byte order
    mov     %al, 3(%r15)
url_tail:
    cmpb    $0, (%rsi)
    je      url_done
    cmpb    $'/', (%rsi)
    jne     bad_url
    cmpb    $0, 1(%rsi)        # only a bare trailing slash is allowed
    jne     bad_url
url_done:

    # Dispatch on argv[1].
    cmp     $2, %r12
    jl      usage_error
    mov     8(%rbx), %rsi       # argv[1]
    lea     cmd_help(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     show_help
    mov     8(%rbx), %rsi
    lea     cmd_h(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     show_help

    mov     8(%rbx), %rsi
    lea     cmd_health(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     cmd_fixed_health
    mov     8(%rbx), %rsi
    lea     cmd_status(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     cmd_fixed_status
    mov     8(%rbx), %rsi
    lea     cmd_peers(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     cmd_fixed_peers
    mov     8(%rbx), %rsi
    lea     cmd_logs(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     cmd_fixed_logs
    mov     8(%rbx), %rsi
    lea     cmd_sub(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     cmd_sub_build
    jmp     usage_error

show_help:
    lea     usage(%rip), %rsi
    mov     $1, %rdi
    call    print_cstr
    xor     %rdi, %rdi
    jmp     exit_with

bad_url:
    lea     err_url(%rip), %rsi
    mov     $2, %rdi
    call    print_cstr
    mov     $2, %rdi
    jmp     exit_with

cmd_fixed_health:
    cmp     $2, %r12
    jne     usage_error
    lea     path_health(%rip), %rax
    mov     %rax, path_ptr(%rip)
    movb    $0, auth_flag(%rip)
    jmp     build_request
cmd_fixed_status:
    cmp     $2, %r12
    jne     usage_error
    lea     path_status(%rip), %rax
    mov     %rax, path_ptr(%rip)
    movb    $1, auth_flag(%rip)
    jmp     build_request
cmd_fixed_peers:
    cmp     $2, %r12
    jne     usage_error
    lea     path_peers(%rip), %rax
    mov     %rax, path_ptr(%rip)
    movb    $1, auth_flag(%rip)
    jmp     build_request
cmd_fixed_logs:
    cmp     $2, %r12
    jne     usage_error
    lea     path_logs(%rip), %rax
    mov     %rax, path_ptr(%rip)
    movb    $1, auth_flag(%rip)
    jmp     build_request

cmd_sub_build:
    cmp     $3, %r12
    jl      usage_error
    cmp     $4, %r12
    jg      usage_error
    # Validate format (argv[3] or default "plain") into %r13.
    lea     fmt_plain(%rip), %r13
    cmp     $4, %r12
    jne     1f
    mov     24(%rbx), %r13      # argv[3]
    mov     %r13, %rsi
    lea     fmt_plain(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     1f
    mov     %r13, %rsi
    lea     fmt_clash(%rip), %rdi
    call    streq
    test    %rax, %rax
    jnz     1f
    mov     %r13, %rsi
    lea     fmt_singbox(%rip), %rdi
    call    streq
    test    %rax, %rax
    jz      bad_format
1:  # Build pathbuf = /sub/<url-encoded argv[2]>?format=<fmt>
    lea     pathbuf(%rip), %r14
    lea     path_sub(%rip), %rsi
    call    append_cstr
    mov     16(%rbx), %rsi      # argv[2] = subscription token
encode_loop:
    movzbq  (%rsi), %rax
    test    %rax, %rax
    jz      encode_done
    # Unreserved: A-Z a-z 0-9 - _ . ~
    cmp     $'A', %rax
    jb      2f
    cmp     $'Z', %rax
    jbe     5f
2:  cmp     $'a', %rax
    jb      3f
    cmp     $'z', %rax
    jbe     5f
3:  cmp     $'0', %rax
    jb      4f
    cmp     $'9', %rax
    jbe     5f
4:  cmp     $'-', %rax
    je      5f
    cmp     $'_', %rax
    je      5f
    cmp     $'.', %rax
    je      5f
    cmp     $'~', %rax
    je      5f
    # Percent-encode: '%' + two hex digits.
    movb    $'%', (%r14)
    inc     %r14
    lea     hexdigits(%rip), %rcx
    mov     %rax, %rdx
    shr     $4, %rdx
    movzbq  (%rcx,%rdx), %rdx
    mov     %dl, (%r14)
    inc     %r14
    and     $15, %rax
    movzbq  (%rcx,%rax), %rdx
    mov     %dl, (%r14)
    inc     %r14
    inc     %rsi
    jmp     encode_loop
5:  mov     %al, (%r14)
    inc     %r14
    inc     %rsi
    jmp     encode_loop
encode_done:
    lea     query_format(%rip), %rsi
    call    append_cstr
    mov     %r13, %rsi
    call    append_cstr
    movb    $0, (%r14)
    lea     pathbuf(%rip), %rax
    mov     %rax, path_ptr(%rip)
    movb    $0, auth_flag(%rip)
    jmp     build_request

bad_format:
    lea     err_format(%rip), %rsi
    mov     $2, %rdi
    call    print_cstr
    mov     $2, %rdi
    jmp     exit_with

# ------------------------------------------------------------------
build_request:
    cmpb    $0, auth_flag(%rip)
    je      1f
    mov     token_ptr(%rip), %rax
    test    %rax, %rax
    jz      no_token
    cmpb    $0, (%rax)
    je      no_token
1:  lea     reqbuf(%rip), %r14
    lea     req_get(%rip), %rsi
    call    append_cstr
    mov     path_ptr(%rip), %rsi
    call    append_cstr
    lea     req_http(%rip), %rsi
    call    append_cstr
    # Host: A.B.C.D:port
    lea     sockaddr(%rip), %r15
    movzbq  4(%r15), %rax
    call    append_decimal
    movb    $'.', (%r14)
    inc     %r14
    movzbq  5(%r15), %rax
    call    append_decimal
    movb    $'.', (%r14)
    inc     %r14
    movzbq  6(%r15), %rax
    call    append_decimal
    movb    $'.', (%r14)
    inc     %r14
    movzbq  7(%r15), %rax
    call    append_decimal
    movb    $':', (%r14)
    inc     %r14
    mov     port_val(%rip), %rax
    call    append_decimal
    lea     req_headers(%rip), %rsi
    call    append_cstr
    cmpb    $0, auth_flag(%rip)
    je      2f
    lea     req_auth(%rip), %rsi
    call    append_cstr
    mov     token_ptr(%rip), %rsi
    call    append_cstr
    lea     req_crlf(%rip), %rsi
    call    append_cstr
2:  lea     req_end(%rip), %rsi
    call    append_cstr
    lea     reqbuf(%rip), %rax
    sub     %rax, %r14          # %r14 = request length
    mov     %r14, req_len(%rip)

    # socket(AF_INET=2, SOCK_STREAM=1, 0) -> fd in %r12
    mov     $41, %rax
    mov     $2, %rdi
    mov     $1, %rsi
    xor     %rdx, %rdx
    syscall
    test    %rax, %rax
    js      net_fail
    mov     %rax, %r12

    # connect(fd, &sockaddr, 16)
    mov     $42, %rax
    mov     %r12, %rdi
    lea     sockaddr(%rip), %rsi
    mov     $16, %rdx
    syscall
    test    %rax, %rax
    js      net_fail

    # send loop: write(fd, reqbuf + sent, req_len - sent)
    xor     %r13, %r13          # sent
send_loop:
    cmp     req_len(%rip), %r13
    jae     send_done
    mov     $1, %rax            # SYS_write
    mov     %r12, %rdi
    lea     reqbuf(%rip), %rsi
    add     %r13, %rsi
    mov     req_len(%rip), %rdx
    sub     %r13, %rdx
    syscall
    test    %rax, %rax
    jle     net_fail
    add     %rax, %r13
    jmp     send_loop
send_done:

    # read loop: print each chunk; keep first 16 bytes for status code.
    movq    $0, head_len(%rip)
read_loop:
    mov     $0, %rax            # SYS_read
    mov     %r12, %rdi
    lea     buffer(%rip), %rsi
    mov     $4096, %rdx
    syscall
    test    %rax, %rax
    jz      read_done
    js      net_fail
    mov     %rax, %r13          # bytes read
    cmpq    $0, head_len(%rip)
    jne     1f
    # copy min(bytes,16) to headbuf
    mov     %r13, %rcx
    cmp     $16, %rcx
    jbe     2f
    mov     $16, %rcx
2:  mov     %rcx, head_len(%rip)
    lea     buffer(%rip), %rsi
    lea     headbuf(%rip), %rdi
    xor     %rdx, %rdx
3:  cmp     %rcx, %rdx
    jae     1f
    movzbq  (%rsi,%rdx), %rax
    mov     %al, (%rdi,%rdx)
    inc     %rdx
    jmp     3b
1:  mov     $1, %rax            # SYS_write to stdout
    mov     $1, %rdi
    lea     buffer(%rip), %rsi
    mov     %r13, %rdx
    syscall
    test    %rax, %rax
    js      net_fail
    jmp     read_loop
read_done:
    mov     $3, %rax            # SYS_close
    mov     %r12, %rdi
    syscall
    # Parse status code digits at headbuf+9 ("HTTP/1.1 NNN").
    cmpq    $12, head_len(%rip)
    jl      http_fail
    lea     headbuf(%rip), %rsi
    movzbq  9(%rsi), %rax
    sub     $'0', %rax
    cmp     $9, %rax
    ja      http_fail
    imul    $100, %rax
    movzbq  10(%rsi), %rcx
    sub     $'0', %rcx
    cmp     $9, %rcx
    ja      http_fail
    imul    $10, %rcx
    add     %rcx, %rax
    movzbq  11(%rsi), %rcx
    sub     $'0', %rcx
    cmp     $9, %rcx
    ja      http_fail
    add     %rcx, %rax
    cmp     $200, %rax
    jl      http_fail
    cmp     $299, %rax
    jg      http_fail
    xor     %rdi, %rdi
    jmp     exit_with

http_fail:
    mov     $1, %rdi
    jmp     exit_with

no_token:
    lea     err_token(%rip), %rsi
    mov     $2, %rdi
    call    print_cstr
    mov     $2, %rdi
    jmp     exit_with

net_fail:
    lea     err_net(%rip), %rsi
    mov     $2, %rdi
    call    print_cstr
    mov     $1, %rdi
    jmp     exit_with

# ------------------------------------------------------------------
    .section .rodata
usage:
    .ascii  "Usage: status <command> [args]\n"
    .ascii  "  health | status | peers | logs\n"
    .ascii  "  sub <token> [plain|clash|singbox]\n"
    .ascii  "  --help\n"
    .ascii  "Env: SVP_AGENT_URL=http://<ipv4>[:port] (default http://127.0.0.1:8787),\n"
    .ascii  "     SVP_AGENT_TOKEN (Bearer for status/peers/logs; never printed)\n"
    .byte   0
err_url:
    .ascii  "error: SVP_AGENT_URL must be http://<ipv4>[:port] (no DNS/TLS in raw syscalls)\n"
    .byte   0
err_token:
    .ascii  "error: SVP_AGENT_TOKEN is not set (required for this command)\n"
    .byte   0
err_format:
    .ascii  "error: format must be plain, clash or singbox\n"
    .byte   0
err_net:
    .ascii  "error: cannot reach agent (socket/connect/read failed)\n"
    .byte   0

env_token:   .asciz "SVP_AGENT_TOKEN="
env_url:     .asciz "SVP_AGENT_URL="
scheme_http: .asciz "http://"
cmd_help:    .asciz "--help"
cmd_h:       .asciz "-h"
cmd_health:  .asciz "health"
cmd_status:  .asciz "status"
cmd_peers:   .asciz "peers"
cmd_logs:    .asciz "logs"
cmd_sub:     .asciz "sub"
fmt_plain:   .asciz "plain"
fmt_clash:   .asciz "clash"
fmt_singbox: .asciz "singbox"
path_health: .asciz "/api/health"
path_status: .asciz "/api/status"
path_peers:  .asciz "/api/peers"
path_logs:   .asciz "/api/logs"
path_sub:    .asciz "/sub/"
query_format:.asciz "?format="
req_get:     .asciz "GET "
req_http:    .asciz " HTTP/1.1\r\nHost: "
req_headers: .asciz "\r\nAccept: application/json\r\n"
req_auth:    .asciz "Authorization: Bearer "
req_crlf:    .asciz "\r\n"
req_end:     .asciz "Connection: close\r\n\r\n"
hexdigits:   .ascii "0123456789ABCDEF"

    .section .data
    # struct sockaddr_in for 127.0.0.1:8787 (patched from SVP_AGENT_URL)
sockaddr:
    .byte   2, 0                # AF_INET
    .byte   0x22, 0x53          # port 8787, network byte order
    .byte   127, 0, 0, 1
    .byte   0, 0, 0, 0, 0, 0, 0, 0
port_val:
    .quad   8787

    .section .bss
token_ptr:  .skip 8
url_ptr:    .skip 8
path_ptr:   .skip 8
req_len:    .skip 8
head_len:   .skip 8
auth_flag:  .skip 1
pathbuf:    .skip 1024
reqbuf:     .skip 8192
headbuf:    .skip 16
buffer:     .skip 4096
