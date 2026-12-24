-- Secure VPN Panel - example database schema (SQLite dialect).
-- A starting point for storing servers, users, WireGuard-style peers and an
-- audit log. Seed rows use placeholders only: replace every REPLACE_WITH_*
-- value, and store password/token HASHES, never the secrets themselves.
--
-- Try it:  sqlite3 panel.db < schema.sql
--          sqlite3 panel.db "SELECT * FROM peers;"

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS servers (
    id          INTEGER PRIMARY KEY,
    name        TEXT NOT NULL UNIQUE,
    host        TEXT NOT NULL,               -- hostname or IP clients connect to
    agent_url   TEXT NOT NULL DEFAULT 'http://127.0.0.1:8787',
    -- SHA-256 (or stronger) hash of the agent Bearer token, never the token.
    token_hash  TEXT NOT NULL,
    protocol    TEXT NOT NULL DEFAULT 'wireguard'
                CHECK (protocol IN ('wireguard', 'openvpn', 'xray', 'hysteria2')),
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS users (
    id            INTEGER PRIMARY KEY,
    username      TEXT NOT NULL UNIQUE,
    email         TEXT UNIQUE,
    password_hash TEXT NOT NULL,             -- e.g. Argon2id/bcrypt hash
    is_admin      INTEGER NOT NULL DEFAULT 0 CHECK (is_admin IN (0, 1)),
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at    TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS peers (
    id              INTEGER PRIMARY KEY,
    server_id       INTEGER NOT NULL REFERENCES servers(id) ON DELETE CASCADE,
    user_id         INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name            TEXT NOT NULL,
    public_key      TEXT NOT NULL UNIQUE,    -- peer public key (not a secret)
    allowed_ips     TEXT NOT NULL,           -- e.g. '10.8.0.2/32'
    rx_bytes        INTEGER NOT NULL DEFAULT 0 CHECK (rx_bytes >= 0),
    tx_bytes        INTEGER NOT NULL DEFAULT 0 CHECK (tx_bytes >= 0),
    last_handshake  TEXT,                    -- NULL = never connected
    expires_at      TEXT,                    -- NULL = no expiry
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at      TEXT NOT NULL DEFAULT (datetime('now')),
    UNIQUE (server_id, allowed_ips)
);

CREATE TABLE IF NOT EXISTS logs (
    id          INTEGER PRIMARY KEY,
    server_id   INTEGER REFERENCES servers(id) ON DELETE SET NULL,
    user_id     INTEGER REFERENCES users(id) ON DELETE SET NULL,
    level       TEXT NOT NULL DEFAULT 'info'
                CHECK (level IN ('debug', 'info', 'warning', 'error')),
    event       TEXT NOT NULL,               -- e.g. 'peer.created', 'auth.failed'
    message     TEXT NOT NULL DEFAULT '',
    created_at  TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE INDEX IF NOT EXISTS idx_peers_server_active ON peers(server_id, is_active);
CREATE INDEX IF NOT EXISTS idx_peers_user          ON peers(user_id);
CREATE INDEX IF NOT EXISTS idx_logs_created        ON logs(created_at);
CREATE INDEX IF NOT EXISTS idx_logs_event          ON logs(event);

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

INSERT OR IGNORE INTO logs (server_id, user_id, level, event, message)
VALUES (1, 1, 'info', 'peer.created', 'Seed example row - safe to delete.');

-- ---------------------------------------------------------------------------
-- Useful queries
-- ---------------------------------------------------------------------------

-- Active peers per server.
SELECT s.name AS server, COUNT(p.id) AS active_peers
FROM servers s
LEFT JOIN peers p ON p.server_id = s.id AND p.is_active = 1
GROUP BY s.name
ORDER BY active_peers DESC;

-- Traffic totals per user (all their peers).
SELECT u.username,
       COUNT(p.id)          AS peers,
       COALESCE(SUM(p.rx_bytes), 0) AS rx_bytes,
       COALESCE(SUM(p.tx_bytes), 0) AS tx_bytes
FROM users u
LEFT JOIN peers p ON p.user_id = u.id
GROUP BY u.username
ORDER BY tx_bytes DESC;

-- Peers expiring within the next 7 days (still active).
SELECT p.name, u.username, s.name AS server, p.expires_at
FROM peers p
JOIN users u   ON u.id = p.user_id
JOIN servers s ON s.id = p.server_id
WHERE p.is_active = 1
  AND p.expires_at IS NOT NULL
  AND p.expires_at BETWEEN datetime('now') AND datetime('now', '+7 days')
ORDER BY p.expires_at;

-- Peers that have never handshaked (config issued but never used).
SELECT p.name, u.username, s.name AS server, p.created_at
FROM peers p
JOIN users u   ON u.id = p.user_id
JOIN servers s ON s.id = p.server_id
WHERE p.is_active = 1 AND p.last_handshake IS NULL
ORDER BY p.created_at;

-- Most recent log entries.
SELECT created_at, level, event, message
FROM logs
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- Failed-auth attempts in the last 24 hours, per server.
SELECT COALESCE(s.name, '(unknown)') AS server, COUNT(*) AS failures
FROM logs l
LEFT JOIN servers s ON s.id = l.server_id
WHERE l.event = 'auth.failed'
  AND l.created_at >= datetime('now', '-1 day')
GROUP BY server
ORDER BY failures DESC;
