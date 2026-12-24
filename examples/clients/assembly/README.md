# Assembly client example (x86-64 Linux, GAS)

A raw-syscall demo: no libc, just `socket` / `connect` / `write` / `read`.
It connects to **127.0.0.1:8787**, sends `GET /api/health HTTP/1.0`, prints the
raw HTTP response (status line, headers and body) to stdout, and exits `1` if
any syscall fails.

Limitations, by design: the address/port are compiled into the `sockaddr`
bytes in `status.s` (edit them to point elsewhere — the port is stored in
network byte order), it speaks plain HTTP only, and it calls only the public
`/api/health` endpoint because there is no environment/token parsing for the
authenticated `/api/status` endpoint.

## Prerequisites

- x86-64 Linux
- GNU assembler + linker (`as` and `ld`, from the `binutils` package)
- The agent listening on 127.0.0.1:8787 (see `examples/install-agent.sh`)

## Build and run

```sh
as status.s -o status.o
ld status.o -o status
./status
echo "exit code: $?"
```

Expected output is the agent's raw health response, e.g. an
`HTTP/1.1 200 OK` status line followed by the JSON body.
