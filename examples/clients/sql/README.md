# SQL — panel database schema + queries

The storage artifact for the panel (SQLite dialect): `schema.sql`
creates the tables, indexes, triggers and views; `queries.sql` holds
the named queries the panel/agent run against them.

## Tables

| Table | Holds |
|---|---|
| `servers` | VPS/agent rows (host, agent URL, token **hash**, protocol, WireGuard interface/port) |
| `users` | Panel accounts (Argon2id/bcrypt password hash, admin flag, traffic quota) |
| `peers` | WireGuard peers (public key, allowed IPs, RX/TX counters, handshake, expiry) |
| `subscriptions` | `/sub/<token>` bodies (plain/clash/singbox) + userinfo counters and expiry |
| `sub_tokens` | Subscription token **hashes** (SHA-256), label, use count, revocation |
| `api_tokens` | Panel API token hashes with scopes and expiry |
| `logs` | Append-only audit log |
| `traffic_samples` | Periodic peer counter snapshots for charts/quota |

Views: `v_active_peers`, `v_user_traffic` (quota headroom),
`v_servable_subscriptions` (the `/sub/` hot path), `v_server_summary`.

## Run

```bash
sqlite3 panel.db < schema.sql
sqlite3 panel.db "SELECT * FROM v_active_peers;"
sqlite3 panel.db < queries.sql
```

## Notes

- Only hashes of passwords/tokens are stored; seed rows are
  `REPLACE_WITH_*` placeholders.
- `queries.sql` is read-only when run as a file; write queries
  (record sub use, rotate token, disable expired peers) are included
  as commented, parameterised templates.
- The dialect is SQLite; porting to MySQL/PostgreSQL is mostly
  `datetime('now')` → `NOW()` and autoincrement syntax.
