-- Secure VPN Panel - complete example database schema (SQLite dialect).
--
-- Covers the panel's storage needs: servers, users, WireGuard peers,
-- subscriptions (the /sub/<token> bodies), API/agent tokens and an
-- audit log, plus views for the common panel queries. Companion file
-- queries.sql holds the named, parameterised queries.
--
-- Security rules baked into the schema:
--   * Store HASHES of passwords, agent tokens and subscription tokens,
--     never the secrets themselves. The agent compares the SHA-256 of
--     the presented subscription token against sub_tokens.token_hash;
--     the plaintext token exists only in the user's subscription URL.
--   * Seed rows use REPLACE_WITH_* placeholders only.
--
-- Try it:  sqlite3 panel.db < schema.sql
--          sqlite3 panel.db "SELECT * FROM v_active_peers;"
--          sqlite3 panel.db < queries.sql

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;

-- ---------------------------------------------------------------------------
-- Servers: one row per VPS / agent the panel manages.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS servers (
    id          INTEGER PRIMARY KEY,
    name        TEXT NOT NULL UNIQUE,
    host        TEXT NOT NULL,               -- hostname/IP clients connect to
    agent_url   TEXT NOT NULL DEFAULT 'http://127.0.0.1:8787',
    -- SHA-256 (or stronger) hash of the agent Bearer token, never the token.
    token_hash  TEXT NOT NULL,
    protocol    TEXT NOT NULL DEFAULT 'wireguard'
                CHECK (protocol IN ('wireguard', 'openvpn', 'xray', 'hysteria2')),
    wg_interface TEXT NOT NULL DEFAULT 'wg0',
    wg_port     INTEGER NOT NULL DEFAULT 51820
                CHECK (wg_port BETWEEN 1 AND 65535),
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at  TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

-- ---------------------------------------------------------------------------
-- Users: panel accounts. password_hash is Argon2id/bcrypt, never plaintext.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
    id            INTEGER PRIMARY KEY,
    username      TEXT NOT NULL UNIQUE,
    email         TEXT UNIQUE,
    password_hash TEXT NOT NULL,
    is_admin      INTEGER NOT NULL DEFAULT 0 CHECK (is_admin IN (0, 1)),
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    -- Per-user traffic quota across all peers; NULL = unlimited.
    quota_bytes   INTEGER CHECK (quota_bytes IS NULL OR quota_bytes >= 0),
    created_at    TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

-- ---------------------------------------------------------------------------
-- Peers: one WireGuard peer (device) belonging to a user on a server.
-- public_key is not a secret; the private key never leaves the device.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS peers (
    id              INTEGER PRIMARY KEY,
    server_id       INTEGER NOT NULL REFERENCES servers(id) ON DELETE CASCADE,
    user_id         INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name            TEXT NOT NULL,
    public_key      TEXT NOT NULL UNIQUE,    -- 44-char base64
    allowed_ips     TEXT NOT NULL,           -- e.g. '10.8.0.2/32'
    rx_bytes        INTEGER NOT NULL DEFAULT 0 CHECK (rx_bytes >= 0),
    tx_bytes        INTEGER NOT NULL DEFAULT 0 CHECK (tx_bytes >= 0),
    last_handshake  TEXT,                    -- NULL = never connected
    expires_at      TEXT,                    -- NULL = no expiry
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at      TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at      TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (server_id, allowed_ips)
);

-- ---------------------------------------------------------------------------
-- Subscriptions: what GET /sub/<token> serves. One subscription belongs
-- to a user (optionally pinned to a server) and carries the three body
-- formats the agent can return (?format=plain|clash|singbox) plus the
-- Subscription-Userinfo counters (upload/download/total/expire).
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS subscriptions (
    id            INTEGER PRIMARY KEY,
    user_id       INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    server_id     INTEGER REFERENCES servers(id) ON DELETE SET NULL,
    title         TEXT NOT NULL DEFAULT 'Secure VPN',
    filename      TEXT NOT NULL DEFAULT 'subscription.txt',
    body_plain    TEXT NOT NULL DEFAULT '',  -- share links, one per line
    body_clash    TEXT,                      -- NULL = derive/serve plain
    body_singbox  TEXT,                      -- NULL = derive/serve plain
    upload_bytes  INTEGER NOT NULL DEFAULT 0 CHECK (upload_bytes >= 0),
    download_bytes INTEGER NOT NULL DEFAULT 0 CHECK (download_bytes >= 0),
    total_bytes   INTEGER CHECK (total_bytes IS NULL OR total_bytes >= 0),
    expires_at    TEXT,                      -- NULL = no expiry
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at    TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

-- Subscription tokens: the secret in /sub/<token>. Only the SHA-256
-- hash is stored; rotating a token = insert new row, revoke the old.
CREATE TABLE IF NOT EXISTS sub_tokens (
    id              INTEGER PRIMARY KEY,
    subscription_id INTEGER NOT NULL
                    REFERENCES subscriptions(id) ON DELETE CASCADE,
    token_hash      TEXT NOT NULL UNIQUE,    -- hex SHA-256 of the token
    label           TEXT NOT NULL DEFAULT '',
    last_used_at    TEXT,
    use_count       INTEGER NOT NULL DEFAULT 0 CHECK (use_count >= 0),
    revoked_at      TEXT,                    -- NULL = still valid
    created_at      TEXT NOT NULL DEFAULT (datetime('now'))
);

-- API tokens: panel-issued tokens for programmatic access (distinct
-- from the per-server agent token). Hash only, scoped, expirable.
CREATE TABLE IF NOT EXISTS api_tokens (
    id           INTEGER PRIMARY KEY,
    user_id      INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash   TEXT NOT NULL UNIQUE,       -- hex SHA-256 of the token
    label        TEXT NOT NULL DEFAULT '',
    scopes       TEXT NOT NULL DEFAULT 'read'
                 CHECK (scopes IN ('read', 'read,write', 'admin')),
    last_used_at TEXT,
    expires_at   TEXT,
    revoked_at   TEXT,
    created_at   TEXT NOT NULL DEFAULT (datetime('now'))
);

-- ---------------------------------------------------------------------------
-- Audit log: append-only. Never log tokens, passwords or /sub/ paths.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS logs (
    id          INTEGER PRIMARY KEY,
    server_id   INTEGER REFERENCES servers(id) ON DELETE SET NULL,
    user_id     INTEGER REFERENCES users(id) ON DELETE SET NULL,
    level       TEXT NOT NULL DEFAULT 'info'
                CHECK (level IN ('debug', 'info', 'warning', 'error')),
    event       TEXT NOT NULL,  -- 'peer.created', 'auth.failed', 'sub.served'
    message     TEXT NOT NULL DEFAULT '',
    created_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

-- Traffic samples: periodic snapshots of peer counters, for charts
-- and quota accounting (counters reset when the interface restarts,
-- so deltas between samples are what you bill).
CREATE TABLE IF NOT EXISTS traffic_samples (
    id          INTEGER PRIMARY KEY,
    peer_id     INTEGER NOT NULL REFERENCES peers(id) ON DELETE CASCADE,
    rx_bytes    INTEGER NOT NULL CHECK (rx_bytes >= 0),
    tx_bytes    INTEGER NOT NULL CHECK (tx_bytes >= 0),
    sampled_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_peers_server_active ON peers(server_id, is_active);
CREATE INDEX IF NOT EXISTS idx_peers_user          ON peers(user_id);
CREATE INDEX IF NOT EXISTS idx_peers_expiry        ON peers(expires_at);
CREATE INDEX IF NOT EXISTS idx_subs_user           ON subscriptions(user_id, is_active);
CREATE INDEX IF NOT EXISTS idx_sub_tokens_sub      ON sub_tokens(subscription_id);
CREATE INDEX IF NOT EXISTS idx_api_tokens_user     ON api_tokens(user_id);
CREATE INDEX IF NOT EXISTS idx_logs_created        ON logs(created_at);
CREATE INDEX IF NOT EXISTS idx_logs_event          ON logs(event);
CREATE INDEX IF NOT EXISTS idx_traffic_peer_time   ON traffic_samples(peer_id, sampled_at);

-- Keep updated_at honest.
CREATE TRIGGER IF NOT EXISTS trg_servers_updated
AFTER UPDATE ON servers BEGIN
    UPDATE servers SET updated_at = datetime('now') WHERE id = NEW.id;
END;
CREATE TRIGGER IF NOT EXISTS trg_users_updated
AFTER UPDATE ON users BEGIN
    UPDATE users SET updated_at = datetime('now') WHERE id = NEW.id;
END;
CREATE TRIGGER IF NOT EXISTS trg_peers_updated
AFTER UPDATE ON peers BEGIN
    UPDATE peers SET updated_at = datetime('now') WHERE id = NEW.id;
END;
CREATE TRIGGER IF NOT EXISTS trg_subs_updated
AFTER UPDATE ON subscriptions BEGIN
    UPDATE subscriptions SET updated_at = datetime('now') WHERE id = NEW.id;
END;

-- ---------------------------------------------------------------------------
-- Views
-- ---------------------------------------------------------------------------

-- Peers that should currently exist on their server's interface.
CREATE VIEW IF NOT EXISTS v_active_peers AS
SELECT p.id, p.name, p.public_key, p.allowed_ips,
       p.rx_bytes, p.tx_bytes, p.last_handshake, p.expires_at,
       s.name AS server_name, s.host AS server_host,
       u.username
FROM peers p
JOIN servers s ON s.id = p.server_id AND s.is_active = 1
JOIN users   u ON u.id = p.user_id   AND u.is_active = 1
WHERE p.is_active = 1
  AND (p.expires_at IS NULL OR p.expires_at > datetime('now'));

-- Traffic totals + quota headroom per user.
CREATE VIEW IF NOT EXISTS v_user_traffic AS
SELECT u.id AS user_id, u.username, u.quota_bytes,
       COUNT(p.id) AS peers,
       COALESCE(SUM(p.rx_bytes), 0) AS rx_bytes,
       COALESCE(SUM(p.tx_bytes), 0) AS tx_bytes,
       COALESCE(SUM(p.rx_bytes + p.tx_bytes), 0) AS total_bytes,
       CASE WHEN u.quota_bytes IS NULL THEN NULL
            ELSE u.quota_bytes - COALESCE(SUM(p.rx_bytes + p.tx_bytes), 0)
       END AS quota_remaining_bytes
FROM users u
LEFT JOIN peers p ON p.user_id = u.id AND p.is_active = 1
GROUP BY u.id, u.username, u.quota_bytes;

-- Subscriptions that /sub/<token> may serve right now, with the
-- Subscription-Userinfo fields the agent emits.
CREATE VIEW IF NOT EXISTS v_servable_subscriptions AS
SELECT sub.id, sub.user_id, sub.title, sub.filename,
       sub.body_plain, sub.body_clash, sub.body_singbox,
       sub.upload_bytes, sub.download_bytes, sub.total_bytes,
       sub.expires_at, t.id AS token_id
FROM subscriptions sub
JOIN sub_tokens t ON t.subscription_id = sub.id AND t.revoked_at IS NULL
JOIN users u ON u.id = sub.user_id AND u.is_active = 1
WHERE sub.is_active = 1
  AND (sub.expires_at IS NULL OR sub.expires_at > datetime('now'))
  AND (sub.total_bytes IS NULL
       OR sub.upload_bytes + sub.download_bytes < sub.total_bytes);

-- Per-server rollup for the panel dashboard.
CREATE VIEW IF NOT EXISTS v_server_summary AS
SELECT s.id, s.name, s.host, s.protocol, s.is_active,
       COUNT(p.id) AS active_peers,
       COALESCE(SUM(p.rx_bytes), 0) AS rx_bytes,
       COALESCE(SUM(p.tx_bytes), 0) AS tx_bytes,
       MAX(p.last_handshake) AS last_handshake
FROM servers s
LEFT JOIN peers p ON p.server_id = s.id AND p.is_active = 1
GROUP BY s.id, s.name, s.host, s.protocol, s.is_active;

-- ---------------------------------------------------------------------------
-- Seed example rows (placeholders - replace before any real use)
-- ---------------------------------------------------------------------------
INSERT OR IGNORE INTO servers (id, name, host, agent_url, token_hash, protocol)
VALUES (1, 'example-server', 'vpn.example.com',
        'https://vpn.example.com', 'REPLACE_WITH_SHA256_HASH_OF_AGENT_TOKEN',
        'wireguard');

INSERT OR IGNORE INTO users (id, username, email, password_hash, is_admin)
VALUES (1, 'admin', 'admin@example.com',
        'REPLACE_WITH_ARGON2ID_PASSWORD_HASH', 1),
       (2, 'example-user', 'user@example.com',
        'REPLACE_WITH_ARGON2ID_PASSWORD_HASH', 0);

INSERT OR IGNORE INTO peers
    (id, server_id, user_id, name, public_key, allowed_ips, expires_at)
VALUES (1, 1, 2, 'example-user-phone',
        'REPLACE_WITH_PEER_PUBLIC_KEY=', '10.8.0.2/32',
        datetime('now', '+30 days'));

INSERT OR IGNORE INTO subscriptions
    (id, user_id, server_id, title, body_plain, total_bytes, expires_at)
VALUES (1, 2, 1, 'Example subscription',
        'wireguard://REPLACE_WITH_SHARE_LINK', 107374182400,
        datetime('now', '+30 days'));

INSERT OR IGNORE INTO sub_tokens (id, subscription_id, token_hash, label)
VALUES (1, 1, 'REPLACE_WITH_SHA256_HASH_OF_SUB_TOKEN', 'example');

INSERT OR IGNORE INTO logs (server_id, user_id, level, event, message)
VALUES (1, 1, 'info', 'peer.created', 'Seed example row - safe to delete.');
