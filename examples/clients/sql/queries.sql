-- Secure VPN Panel - named queries for schema.sql (SQLite dialect).
--
-- Run the whole file against the seeded example database:
--   sqlite3 panel.db < schema.sql
--   sqlite3 panel.db < queries.sql
-- In application code, bind the :named parameters instead of inlining
-- values, and always hash tokens before lookup (SHA-256 hex).

-- @name: lookup_subscription_by_token_hash
-- The /sub/<token> hot path: hash the presented token, look it up,
-- serve the requested format. (Demo value matches no seed row hash
-- until you replace the placeholder, so this returns nothing as-is.)
SELECT id, title, filename, body_plain, body_clash, body_singbox,
       upload_bytes, download_bytes, total_bytes, expires_at
FROM v_servable_subscriptions
WHERE token_id = (SELECT id FROM sub_tokens
                  WHERE token_hash = 'REPLACE_WITH_SHA256_HASH_OF_SUB_TOKEN'
                    AND revoked_at IS NULL);

-- @name: record_sub_use
-- After serving a subscription (bind :token_id):
--   UPDATE sub_tokens
--   SET use_count = use_count + 1, last_used_at = datetime('now')
--   WHERE id = :token_id;

-- @name: rotate_sub_token
-- Revoke every current token for a subscription, then insert the new
-- hash (bind :subscription_id, :new_token_hash):
--   UPDATE sub_tokens SET revoked_at = datetime('now')
--   WHERE subscription_id = :subscription_id AND revoked_at IS NULL;
--   INSERT INTO sub_tokens (subscription_id, token_hash)
--   VALUES (:subscription_id, :new_token_hash);

-- @name: active_peers_per_server
SELECT server_name, COUNT(*) AS active_peers
FROM v_active_peers
GROUP BY server_name
ORDER BY active_peers DESC;

-- @name: server_summary
SELECT name, host, protocol, active_peers, rx_bytes, tx_bytes,
       last_handshake
FROM v_server_summary
ORDER BY name;

-- @name: user_traffic_and_quota
SELECT username, peers, rx_bytes, tx_bytes, total_bytes,
       quota_bytes, quota_remaining_bytes
FROM v_user_traffic
ORDER BY total_bytes DESC;

-- @name: users_over_quota
SELECT username, total_bytes, quota_bytes
FROM v_user_traffic
WHERE quota_remaining_bytes IS NOT NULL AND quota_remaining_bytes <= 0;

-- @name: peers_expiring_soon
SELECT p.name, u.username, s.name AS server, p.expires_at
FROM peers p
JOIN users u   ON u.id = p.user_id
JOIN servers s ON s.id = p.server_id
WHERE p.is_active = 1
  AND p.expires_at IS NOT NULL
  AND p.expires_at BETWEEN datetime('now') AND datetime('now', '+7 days')
ORDER BY p.expires_at;

-- @name: subscriptions_expiring_soon
SELECT sub.title, u.username, sub.expires_at,
       sub.upload_bytes + sub.download_bytes AS used_bytes,
       sub.total_bytes
FROM subscriptions sub
JOIN users u ON u.id = sub.user_id
WHERE sub.is_active = 1
  AND sub.expires_at IS NOT NULL
  AND sub.expires_at BETWEEN datetime('now') AND datetime('now', '+7 days')
ORDER BY sub.expires_at;

-- @name: peers_never_connected
SELECT p.name, u.username, s.name AS server, p.created_at
FROM peers p
JOIN users u   ON u.id = p.user_id
JOIN servers s ON s.id = p.server_id
WHERE p.is_active = 1 AND p.last_handshake IS NULL
ORDER BY p.created_at;

-- @name: next_free_allowed_ip_hint
-- Highest used 10.8.0.x host octet on a server (bind :server_id);
-- the panel picks max+1 and checks the UNIQUE constraint on insert.
SELECT COALESCE(MAX(CAST(substr(allowed_ips, 8,
                    instr(allowed_ips, '/') - 8) AS INTEGER)), 1)
       AS highest_host_octet
FROM peers
WHERE server_id = 1 AND allowed_ips LIKE '10.8.0.%/32';

-- @name: recent_logs
SELECT created_at, level, event, message
FROM logs
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- @name: failed_auth_last_24h
SELECT COALESCE(s.name, '(unknown)') AS server, COUNT(*) AS failures
FROM logs l
LEFT JOIN servers s ON s.id = l.server_id
WHERE l.event = 'auth.failed'
  AND l.created_at >= datetime('now', '-1 day')
GROUP BY server
ORDER BY failures DESC;

-- @name: daily_traffic_delta
-- Bytes moved per day from counter snapshots (handles counter resets
-- by ignoring negative deltas).
SELECT date(sampled_at) AS day,
       SUM(CASE WHEN rx_delta > 0 THEN rx_delta ELSE 0 END) AS rx_bytes,
       SUM(CASE WHEN tx_delta > 0 THEN tx_delta ELSE 0 END) AS tx_bytes
FROM (
    SELECT sampled_at,
           rx_bytes - LAG(rx_bytes) OVER w AS rx_delta,
           tx_bytes - LAG(tx_bytes) OVER w AS tx_delta
    FROM traffic_samples
    WINDOW w AS (PARTITION BY peer_id ORDER BY sampled_at)
)
GROUP BY day
ORDER BY day DESC
LIMIT 30;

-- @name: disable_expired_peers
-- Maintenance job (run periodically; shown as a comment so running
-- this file stays read-only):
--   UPDATE peers SET is_active = 0
--   WHERE is_active = 1 AND expires_at IS NOT NULL
--     AND expires_at <= datetime('now');
