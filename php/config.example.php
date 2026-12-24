<?php
/**
 * Secure VPN Panel — PHP edition (v2.2.0) — example configuration.
 *
 * INSTALL:
 *   1. Copy this file to "config.php" in the same folder:
 *          cp config.example.php config.php
 *   2. Generate a password HASH (never put the plain password here):
 *          php -r "echo password_hash('CHANGE_ME_STRONG_PASSWORD', PASSWORD_DEFAULT), PHP_EOL;"
 *      Paste the printed hash as 'admin_password_hash' below.
 *   3. Edit the other values, then upload. Serve over HTTPS only.
 *
 * config.php contains a credential hash: it is listed in .gitignore,
 * must never be committed, and direct web access to it is denied by
 * the bundled .htaccess (Apache). See README.md for the Nginx rules.
 *
 * نصب: این فایل را با نام config.php کپی کنید، هش رمز عبور را با دستور
 * بالا بسازید و جایگزین کنید. رمز خام را هرگز اینجا ننویسید.
 */

declare(strict_types=1);

return [
    // Admin login name (change it; do not keep a guessable one).
    'admin_username' => 'admin',

    // PLACEHOLDER ONLY — replace with the output of password_hash().
    // While this placeholder is in place, login is disabled on purpose.
    'admin_password_hash' => 'REPLACE_WITH_PASSWORD_HASH',

    // Shown in the page title and header.
    'panel_name' => 'Secure VPN Panel',

    // Defaults pre-filled in the server / client forms.
    'default_dns' => '1.1.1.1, 1.0.0.1',
    'default_mtu' => 1420,
    'default_port' => 51820,
    'default_allowed_ips' => '0.0.0.0/0, ::/0',
    'default_client_address' => '10.8.0.2/32',

    // Where servers, clients and logs are stored (JSON, flock-protected).
    // Best practice: point this OUTSIDE the web root, e.g.
    //   '/home/youruser/private/secure-vpn-panel-data.json'
    // If it stays in this folder, keep the bundled .htaccess in place
    // (Apache) or add the Nginx deny rules from README.md.
    // The file is created automatically on first use; the folder must
    // be writable by the web-server user.
    'data_file' => __DIR__ . '/data.json',

    // Timezone used for log timestamps and expiry checks.
    'timezone' => 'UTC',
];
