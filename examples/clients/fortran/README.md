# Fortran — offline config/subscription tools

Fortran has no HTTP client in its standard library, so this is the
real offline artifact instead of a fake API client: a WireGuard
config validator, a subscription-body builder, and a config
generator in one program.

## Build & run

```bash
gfortran -O2 -std=f2018 -o status status.f90
./status validate wg0.conf
./status build-sub links.txt plain
./status gen-config <private-key> 10.8.0.2/32 <peer-public-key> \
    vpn.example.com:51820 0.0.0.0/0 1.1.1.1
./status --help
```

## Subcommands

| Command | What it does |
|---|---|
| `validate <file>` (or bare `<file>`) | Validate a WireGuard config: sections, required keys, 44-char base64 keys, CIDR syntax, endpoint/port ranges, duplicate AllowedIPs, unknown keys. Exit 0 OK (warnings allowed), 1 errors, 2 usage/IO |
| `build-sub <links.txt> [plain\|clash\|singbox]` | Build a `/sub/<token>` body from share links (one per line). `plain` = base64 of the joined links (the interoperable format); `clash`/`singbox` = valid config skeletons with links recorded as comments/metadata |
| `gen-config <priv> <addr-cidr> <pub> <endpoint> <allowed-ips> [dns]` | Print a validated WireGuard client config |

No environment variables; no network access. The clash/singbox
skeletons are labelled as such in their output: converting share
links into native proxy objects is protocol-specific parsing for the
panel backend.
