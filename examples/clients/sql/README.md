# SQL schema example

`schema.sql` is a starting-point database schema (SQLite dialect) for a VPN
panel: `servers`, `users`, `peers` (WireGuard-style client peers with traffic
counters and expiry) and an audit `logs` table, plus indexes, placeholder seed
rows, and useful queries (active peers per server, traffic per user, peers
expiring soon, never-connected peers, recent logs, failed-auth counts).

This is a schema example, not an API client: it does not call `/api/health` or
`/api/status`.

## Prerequisites

- `sqlite3` CLI (or any SQLite library). The DDL is close to standard SQL;
  for PostgreSQL/MySQL, replace `INTEGER PRIMARY KEY` with an identity/serial
  column and `datetime('now')` with `CURRENT_TIMESTAMP` / interval arithmetic.

## Run

```sh
# Create the database, insert the seed rows, and run the example queries:
sqlite3 panel.db < schema.sql

# Explore afterwards:
sqlite3 panel.db "SELECT name, allowed_ips, expires_at FROM peers;"
sqlite3 panel.db ".tables"
```

The script is idempotent (`IF NOT EXISTS` / `INSERT OR IGNORE`), so re-running
it against the same database is safe.

## Security notes

- Seed rows contain `REPLACE_WITH_*` placeholders only — replace them all.
- Store hashes of passwords and agent tokens (`password_hash`, `token_hash`),
  never the secrets themselves. Peer public keys are not secret.
