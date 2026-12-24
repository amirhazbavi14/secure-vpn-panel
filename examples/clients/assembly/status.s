# Secure VPN Panel - x86-64 Linux assembly API client example.
# Raw syscalls only (no libc): socket/connect/write/read, prints the raw
# HTTP response of GET /api/health from 127.0.0.1:8787, exits 1 on failure.
#
# Limitations (by design, this is a syscall demo): the address/port are
# compiled in (edit sockaddr below), plain HTTP only, and only the public
# /api/health endpoint is called - there is no env/token parsing, so the
# authenticated /api/status endpoint is out of scope here.
#
# Build:  as status.s -o status.o && ld status.o -o status
# Run:    ./status

    .global _start
    .text
_start:
    # socket(AF_INET=2, SOCK_STREAM=1, 0) -> fd in %r12
    mov     $41, %rax               # SYS_socket
    mov     $2, %rdi
    mov     $1, %rsi
    xor     %rdx, %rdx
    syscall
    test    %rax, %rax
    js      fail
    mov     %rax, %r12

    # connect(fd, &sockaddr, 16)
    mov     $42, %rax               # SYS_connect
    mov     %r12, %rdi
    lea     sockaddr(%rip), %rsi
    mov     $16, %rdx
    syscall
    test    %rax, %rax
    js      fail

    # write(fd, request, request_len)
    mov     $1, %rax                # SYS_write
    mov     %r12, %rdi
    lea     request(%rip), %rsi
    mov     $request_len, %rdx
    syscall
    test    %rax, %rax
    js      fail

read_loop:
    # read(fd, buffer, 4096) -> bytes in %r13; 0 = EOF (server closed)
    mov     $0, %rax                # SYS_read
    mov     %r12, %rdi
    lea     buffer(%rip), %rsi
    mov     $4096, %rdx
    syscall
    test    %rax, %rax
    jz      done
    js      fail
    mov     %rax, %r13

    # write(STDOUT=1, buffer, bytes)
    mov     $1, %rax                # SYS_write
    mov     $1, %rdi
    lea     buffer(%rip), %rsi
    mov     %r13, %rdx
    syscall
    test    %rax, %rax
    js      fail
    jmp     read_loop

done:
    mov     $3, %rax                # SYS_close
    mov     %r12, %rdi
    syscall
    xor     %rdi, %rdi              # exit code 0
    mov     $60, %rax               # SYS_exit
    syscall

fail:
    mov     $1, %rdi                # exit code 1
    mov     $60, %rax               # SYS_exit
    syscall

    .section .rodata
request:
    .ascii  "GET /api/health HTTP/1.0\r\n"
    .ascii  "Host: 127.0.0.1:8787\r\n"
    .ascii  "Connection: close\r\n"
    .ascii  "\r\n"
    .equ    request_len, . - request

    # struct sockaddr_in for 127.0.0.1:8787
    #   sin_family = AF_INET (2, little-endian)
    #   sin_port   = 8787 = 0x2253, network byte order -> bytes 22 53
    #   sin_addr   = 127.0.0.1
    #   sin_zero   = 8 padding bytes
sockaddr:
    .byte   2, 0
    .byte   0x22, 0x53
    .byte   127, 0, 0, 1
    .byte   0, 0, 0, 0, 0, 0, 0, 0

    .section .bss
buffer:
    .skip   4096
