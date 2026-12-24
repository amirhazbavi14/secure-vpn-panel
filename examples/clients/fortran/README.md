# Fortran example: WireGuard config validator

Fortran's standard library has no HTTP client, so this is not a fake
API client. It is a real offline tool: `status.f90` validates a
WireGuard `.conf` file (the kind the panel generates) before you hand
it to `wg-quick`.

It checks that `[Interface]` exists with `PrivateKey` and `Address`,
that at least one `[Peer]` exists with `PublicKey` and `AllowedIPs`,
that keys look like 44-character base64, that addresses carry a
`/prefix`, and it reports unknown sections/keys and malformed lines.
Missing `Endpoint` is a warning only (server-side peers omit it).

## Prerequisites

- gfortran (any recent version; the code is Fortran 2008).

## Build and run

```sh
gfortran -O2 -Wall -o status status.f90
./status ../../client.conf.example
./status /etc/wireguard/wg0.conf
```

Example output for a good client config:

```
checked 1 peer(s): 0 error(s), 0 warning(s)
OK
```

Exit code: `0` = OK (warnings allowed), `1` = errors found,
`2` = usage or file-open error. Note the bundled
`client.conf.example` contains placeholder keys, so expect key-format
warnings for it - that is the validator doing its job.

> Untested: no gfortran was available in the environment this example
> was written in, so it has not been compiled here.
