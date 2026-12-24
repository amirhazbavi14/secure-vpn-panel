# Perl client example

Calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent and prints both
responses. Core modules only: the HTTP request is written by hand over
`IO::Socket::INET` (chunked responses are decoded too), so there is
nothing to install from CPAN.

## Prerequisites

- Perl 5 (`perl --version`) — no CPAN modules

## Run

```sh
export SVP_AGENT_URL=http://127.0.0.1:8787   # optional; this is the default
export SVP_AGENT_TOKEN=...                   # the agent's token
perl status.pl
```

Example output:

```
health: 200 {"ok":true,"service":"secure-vpn-panel-agent","version":"2.0.0"}
status: 200 {"ok":true,"version":"2.0.0",...}
```

Exit code is `0` only if both calls return HTTP 200, otherwise `1`.

**Plain HTTP only:** core Perl has no TLS client, so an `https://` base
URL is rejected with an error. That is fine for the local agent; for a
remote agent behind an HTTPS reverse proxy, install `LWP::UserAgent`
plus `LWP::Protocol::https` and use those instead.
