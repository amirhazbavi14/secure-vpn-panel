<?php
/**
 * Secure VPN Panel — PHP edition v2.3.0
 * Single-file panel for shared hosting / VPS. PHP 8+, no Composer,
 * no external libraries. Data lives in a flock-protected JSON file
 * (see config.php 'data_file'); PDO/SQLite would be an alternative
 * for larger installs, but JSON keeps shared-hosting setup trivial.
 *
 * Honest limits:
 *  - This panel manages records and generates WireGuard .conf files.
 *    It does NOT control a live VPS: add/remove the generated [Peer]
 *    block on your server yourself (or via your own agent).
 *  - PHP has no native X25519 key generation, so WireGuard keys are
 *    pasted in (generate with `wg genkey` / `wg pubkey` / `wg genpsk`
 *    or the web panel) and validated as 44-char base64 here.
 *  - Traffic / device limits and expiry are records, not enforcement.
 *  - Subscription links (?sub=<token> / /sub/<token>, see below) serve
 *    the bodies you put in subs.json; they do not create VPN accounts.
 */

declare(strict_types=1);

const PANEL_VERSION = '2.3.0';

/* ------------------------------------------------------------------ */
/* Subscription endpoint (public; the token in the URL is the secret)  */
/*                                                                     */
/*   GET index.php?sub=<token>[&format=plain|clash|singbox]            */
/*   GET /sub/<token>[?format=...]   (needs a rewrite to index.php,    */
/*                                    see README.md)                   */
/*                                                                     */
/* Token map: subs.json next to this file (copy subs.example.json),    */
/* or the SVP_SUB_FILE path / SVP_SUB_TOKENS_JSON env vars. Format:    */
/*   {"<token>": {"body": "...", "bodyClash": "...",                   */
/*                "bodySingbox": "...", "upload": 0, "download": 0,    */
/*                "total": 0, "expire": 0, "filename": "vpn.txt",      */
/*                "title": "My VPN"}}                                  */
/* Handled before config/session/login on purpose: subscription        */
/* clients have no session, and the unguessable token is the           */
/* credential (hash_equals compared, 404 for unknown tokens). The      */
/* audit line goes to the PHP error log with ok/fail + format only —   */
/* never the token. subs.json must never be web-downloadable: the      */
/* bundled .htaccess denies it on Apache; add the Nginx rule from      */
/* README.md, or point SVP_SUB_FILE outside the web root.              */
/* ------------------------------------------------------------------ */

function svp_sub_int($value): int
{
    if (is_bool($value) || !is_numeric($value)) {
        return 0;
    }
    $number = (float)$value;
    return $number > 0 ? (int)floor($number) : 0;
}

function svp_sub_pick(array $entry, array $keys): string
{
    foreach ($keys as $key) {
        if (isset($entry[$key]) && is_string($entry[$key]) && $entry[$key] !== '') {
            return $entry[$key];
        }
    }
    return '';
}

function svp_sub_filename(string $name, string $format): string
{
    $base = basename(str_replace('\\', '/', $name));
    $cleaned = (string)preg_replace('#[^A-Za-z0-9._-]+#', '-', $base);
    $cleaned = trim(substr(trim($cleaned, '.-'), 0, 100), '.-');
    if ($cleaned !== '') {
        return $cleaned;
    }
    return $format === 'clash' ? 'clash.yaml' : ($format === 'singbox' ? 'singbox.json' : 'subscription.txt');
}

function svp_sub_title(array $entry, string $filename): string
{
    $title = trim(mb_substr(svp_sub_pick($entry, ['title', 'profileTitle', 'name']), 0, 100, 'UTF-8'));
    if ($title === '') {
        $title = (string)preg_replace('/\.[^.]*$/', '', $filename);
        if ($title === '') {
            $title = 'Secure VPN Panel';
        }
    }
    // Header values must be ASCII; non-ASCII titles use the base64: form
    // subscription clients understand.
    if (preg_match('/[^\x20-\x7E]/', $title) === 1) {
        return 'base64:' . base64_encode($title);
    }
    return $title;
}

function svp_sub_send(int $code, string $body, array $extraHeaders = []): void
{
    http_response_code($code);
    header('Content-Type: text/plain; charset=UTF-8');
    header('Content-Length: ' . strlen($body));
    header('Cache-Control: no-store');
    header('X-Content-Type-Options: nosniff');
    header('Referrer-Policy: no-referrer');
    foreach ($extraHeaders as $name => $value) {
        header($name . ': ' . $value);
    }
    if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'HEAD') {
        echo $body;
    }
    exit;
}

function svp_handle_sub(string $givenToken): void
{
    $formatRaw = $_GET['format'] ?? 'plain';
    $format = is_string($formatRaw) ? strtolower($formatRaw) : 'invalid';
    $logFormat = in_array($format, ['plain', 'clash', 'singbox'], true) ? $format : 'invalid';

    if (!in_array($_SERVER['REQUEST_METHOD'] ?? 'GET', ['GET', 'HEAD'], true)) {
        error_log('svp sub-fetch fail format=' . $logFormat);
        svp_sub_send(405, "method not allowed\n");
    }

    // Token map: file first, env JSON overrides/extends it (same as agents).
    $tokens = [];
    $subFile = (string)(getenv('SVP_SUB_FILE') ?: (__DIR__ . '/subs.json'));
    if (is_file($subFile)) {
        $decoded = json_decode((string)@file_get_contents($subFile), true);
        if (is_array($decoded)) {
            $tokens = $decoded;
        } else {
            error_log('svp sub-config-error source=file');
        }
    }
    $envJson = (string)(getenv('SVP_SUB_TOKENS_JSON') ?: '');
    if ($envJson !== '') {
        $decoded = json_decode($envJson, true);
        if (is_array($decoded)) {
            $tokens = array_merge($tokens, $decoded);
        } else {
            error_log('svp sub-config-error source=env');
        }
    }

    $entry = null;
    foreach ($tokens as $known => $value) {
        if (hash_equals((string)$known, $givenToken)) {
            $entry = $value; // no early break: compare against every token
        }
    }
    if ($entry === null) {
        error_log('svp sub-fetch fail format=' . $logFormat);
        svp_sub_send(404, "not found\n");
    }
    if ($logFormat === 'invalid') {
        error_log('svp sub-fetch fail format=invalid');
        svp_sub_send(400, "format must be plain, clash or singbox\n");
    }
    if (is_string($entry)) {
        $entry = ['body' => $entry]; // shorthand
    }
    if (!is_array($entry)) {
        $entry = [];
    }
    if ($format === 'clash') {
        $body = svp_sub_pick($entry, ['bodyClash', 'body_clash', 'body']);
    } elseif ($format === 'singbox') {
        $body = svp_sub_pick($entry, ['bodySingbox', 'body_singbox', 'body']);
    } else {
        $body = svp_sub_pick($entry, ['body']);
    }
    if ($body === '') {
        error_log('svp sub-fetch fail format=' . $format);
        svp_sub_send(404, "not found\n");
    }
    $filename = svp_sub_filename(svp_sub_pick($entry, ['filename']), $format);
    $userinfo = 'upload=' . svp_sub_int($entry['upload'] ?? 0)
        . '; download=' . svp_sub_int($entry['download'] ?? 0)
        . '; total=' . svp_sub_int($entry['total'] ?? 0)
        . '; expire=' . svp_sub_int($entry['expire'] ?? 0);
    error_log('svp sub-fetch ok format=' . $format);
    svp_sub_send(200, $body, [
        'subscription-userinfo' => $userinfo,
        'profile-title' => svp_sub_title($entry, $filename),
        'Content-Disposition' => 'attachment; filename="' . $filename . '"',
    ]);
}

$svpSubToken = null;
if (isset($_GET['sub'])) {
    $svpSubToken = is_string($_GET['sub']) ? $_GET['sub'] : '';
} else {
    $svpPath = (string)(parse_url((string)($_SERVER['REQUEST_URI'] ?? ''), PHP_URL_PATH) ?? '');
    if (preg_match('#(?:^|/)sub/([^/]+)/?$#', $svpPath, $svpMatch) === 1) {
        $svpSubToken = rawurldecode($svpMatch[1]);
    }
}
if ($svpSubToken !== null) {
    svp_handle_sub($svpSubToken); // always exits
}

/* ------------------------------------------------------------------ */
/* Configuration                                                       */
/* ------------------------------------------------------------------ */

$configPath = __DIR__ . '/config.php';
if (!is_file($configPath)) {
    http_response_code(503);
    header('Content-Type: text/html; charset=UTF-8');
    echo '<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8">'
        . '<title>Setup required</title></head><body style="font-family:system-ui">'
        . '<h1>Setup required / راه‌اندازی لازم است</h1>'
        . '<p>Copy <code>config.example.php</code> to <code>config.php</code>, '
        . 'generate an admin password hash with '
        . '<code>php -r "echo password_hash(\'YOUR_PASSWORD\', PASSWORD_DEFAULT), PHP_EOL;"</code> '
        . 'and put it in the config. See README.md.</p>'
        . '<p dir="rtl">فایل config.example.php را با نام config.php کپی کنید و هش رمز عبور را در آن قرار دهید.</p>'
        . '</body></html>';
    exit;
}

/** @var array<string,mixed> $config */
$config = require $configPath;
date_default_timezone_set((string)($config['timezone'] ?? 'UTC'));
$panelName = (string)($config['panel_name'] ?? 'Secure VPN Panel');
$adminUser = (string)($config['admin_username'] ?? 'admin');
$adminHash = (string)($config['admin_password_hash'] ?? '');
$hashIsValid = password_get_info($adminHash)['algo'] !== null;

$dataFile = (string)($config['data_file'] ?? (__DIR__ . '/data.json'));
if ($dataFile === '' || $dataFile[0] !== '/' && !preg_match('#^[A-Za-z]:[\\\\/]#', $dataFile)) {
    $dataFile = __DIR__ . '/' . ltrim($dataFile, '/');
}

/* ------------------------------------------------------------------ */
/* Session (httponly + SameSite cookie, Secure on HTTPS)               */
/* ------------------------------------------------------------------ */

$isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
    || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');

session_name('svp_php_session');
session_set_cookie_params([
    'lifetime' => 0,
    'path' => '/',
    'secure' => $isHttps,
    'httponly' => true,
    'samesite' => 'Lax',
]);
session_start();

if (empty($_SESSION['csrf']) || !is_string($_SESSION['csrf'])) {
    $_SESSION['csrf'] = bin2hex(random_bytes(32));
}
if (isset($_GET['lang']) && in_array($_GET['lang'], ['en', 'fa'], true)) {
    $_SESSION['lang'] = $_GET['lang'];
}
$lang = ($_SESSION['lang'] ?? 'en') === 'fa' ? 'fa' : 'en';

/* ------------------------------------------------------------------ */
/* Security headers                                                    */
/* ------------------------------------------------------------------ */

header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: DENY');
header('Referrer-Policy: no-referrer');
header("Content-Security-Policy: default-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; img-src 'self' data:; base-uri 'none'; frame-ancestors 'none'");
header('Cache-Control: no-store');

/* ------------------------------------------------------------------ */
/* Helpers                                                             */
/* ------------------------------------------------------------------ */

function e($value): string
{
    return htmlspecialchars((string)$value, ENT_QUOTES, 'UTF-8');
}

function t(string $key): string
{
    global $lang;
    static $strings = [
        'dashboard' => ['en' => 'Dashboard', 'fa' => 'داشبورد'],
        'servers'   => ['en' => 'Servers', 'fa' => 'سرورها'],
        'users'     => ['en' => 'Users / Clients', 'fa' => 'کاربران'],
        'logs'      => ['en' => 'Logs', 'fa' => 'گزارش‌ها'],
        'login'     => ['en' => 'Login', 'fa' => 'ورود'],
        'logout'    => ['en' => 'Logout', 'fa' => 'خروج'],
        'username'  => ['en' => 'Username', 'fa' => 'نام کاربری'],
        'password'  => ['en' => 'Password', 'fa' => 'رمز عبور'],
        'save'      => ['en' => 'Save', 'fa' => 'ذخیره'],
        'add'       => ['en' => 'Add', 'fa' => 'افزودن'],
        'edit'      => ['en' => 'Edit', 'fa' => 'ویرایش'],
        'delete'    => ['en' => 'Delete', 'fa' => 'حذف'],
        'name'      => ['en' => 'Name', 'fa' => 'نام'],
        'status'    => ['en' => 'Status', 'fa' => 'وضعیت'],
        'active'    => ['en' => 'Active', 'fa' => 'فعال'],
        'disabled'  => ['en' => 'Disabled', 'fa' => 'غیرفعال'],
        'notes'     => ['en' => 'Notes', 'fa' => 'یادداشت'],
        'actions'   => ['en' => 'Actions', 'fa' => 'عملیات'],
        'search'    => ['en' => 'Search', 'fa' => 'جستجو'],
        'dark'      => ['en' => 'Dark mode', 'fa' => 'حالت تاریک'],
        'config'    => ['en' => 'Config', 'fa' => 'کانفیگ'],
        'download'  => ['en' => 'Download .conf', 'fa' => 'دانلود کانفیگ'],
        'expiry'    => ['en' => 'Expiry date', 'fa' => 'تاریخ انقضا'],
        'expired'   => ['en' => 'Expired', 'fa' => 'منقضی‌شده'],
    ];
    return $strings[$key][$lang] ?? $strings[$key]['en'] ?? $key;
}

function csrf_field(): string
{
    return '<input type="hidden" name="csrf" value="' . e($_SESSION['csrf'] ?? '') . '">';
}

function csrf_check(): void
{
    $sent = (string)($_POST['csrf'] ?? '');
    if ($sent === '' || !hash_equals((string)($_SESSION['csrf'] ?? ''), $sent)) {
        http_response_code(403);
        header('Content-Type: text/plain; charset=UTF-8');
        echo "Invalid CSRF token. Go back and try again.\n";
        exit;
    }
}

function redirect(string $page, array $params = []): void
{
    $query = array_merge(['page' => $page], $params);
    header('Location: index.php?' . http_build_query($query));
    exit;
}

function flash(string $type, string $message): void
{
    $_SESSION['flash'] = ['type' => $type, 'msg' => $message];
}

function post_str(string $key, int $maxLen = 500): string
{
    $value = trim((string)($_POST[$key] ?? ''));
    return mb_substr($value, 0, $maxLen);
}

function new_id(): string
{
    return bin2hex(random_bytes(8));
}

function now_str(): string
{
    return date('Y-m-d H:i:s');
}

/** WireGuard keys are 32 bytes, base64-encoded: 44 chars ending in "=". */
function valid_wg_key(string $key): bool
{
    if (strlen($key) !== 44 || !preg_match('#^[A-Za-z0-9+/]{43}=$#', $key)) {
        return false;
    }
    $raw = base64_decode($key, true);
    return $raw !== false && strlen($raw) === 32;
}

function valid_ip_list(string $value): bool
{
    if ($value === '') {
        return false;
    }
    foreach (explode(',', $value) as $part) {
        if (filter_var(trim($part), FILTER_VALIDATE_IP) === false) {
            return false;
        }
    }
    return true;
}

/** Comma-separated CIDR list, e.g. "10.8.0.2/32" or "0.0.0.0/0, ::/0". */
function valid_cidr_list(string $value): bool
{
    if ($value === '') {
        return false;
    }
    foreach (explode(',', $value) as $part) {
        $part = trim($part);
        if (!str_contains($part, '/')) {
            return false;
        }
        [$ip, $prefix] = explode('/', $part, 2);
        $isV6 = str_contains($ip, ':');
        if (filter_var($ip, FILTER_VALIDATE_IP, $isV6 ? FILTER_FLAG_IPV6 : FILTER_FLAG_IPV4) === false) {
            return false;
        }
        if (!preg_match('/^\d{1,3}$/', $prefix) || (int)$prefix > ($isV6 ? 128 : 32)) {
            return false;
        }
    }
    return true;
}

function is_expired(array $user): bool
{
    $expiry = (string)($user['expiry_date'] ?? '');
    return $expiry !== '' && $expiry < date('Y-m-d');
}

/* ------------------------------------------------------------------ */
/* JSON data store (flock-protected)                                   */
/* ------------------------------------------------------------------ */

function default_data(): array
{
    return ['servers' => [], 'users' => [], 'logs' => []];
}

function load_data(string $file): array
{
    if (!is_file($file)) {
        return default_data();
    }
    $handle = fopen($file, 'rb');
    if ($handle === false) {
        return default_data();
    }
    flock($handle, LOCK_SH);
    $raw = stream_get_contents($handle);
    flock($handle, LOCK_UN);
    fclose($handle);
    if ($raw === false || trim($raw) === '') {
        return default_data();
    }
    $decoded = json_decode($raw, true);
    if (!is_array($decoded)) {
        // Never silently overwrite a corrupt file: stop and say so.
        http_response_code(500);
        header('Content-Type: text/plain; charset=UTF-8');
        echo "Data file is corrupt (invalid JSON). Restore it from a backup; it was NOT overwritten.\n";
        exit;
    }
    return array_merge(default_data(), $decoded);
}

function save_data(string $file, array $data): bool
{
    $dir = dirname($file);
    if (!is_dir($dir)) {
        @mkdir($dir, 0700, true);
    }
    $handle = fopen($file, 'c+b');
    if ($handle === false) {
        return false;
    }
    flock($handle, LOCK_EX);
    ftruncate($handle, 0);
    rewind($handle);
    $json = json_encode($data, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    fwrite($handle, ($json === false ? '{}' : $json) . "\n");
    fflush($handle);
    flock($handle, LOCK_UN);
    fclose($handle);
    @chmod($file, 0600);
    return true;
}

function add_log(array &$data, string $type, string $action, string $details = ''): void
{
    $data['logs'][] = [
        'id' => new_id(),
        'time' => now_str(),
        'type' => $type,
        'action' => $action,
        'details' => mb_substr($details, 0, 300),
        'ip' => (string)($_SERVER['REMOTE_ADDR'] ?? ''),
    ];
    if (count($data['logs']) > 500) {
        $data['logs'] = array_slice($data['logs'], -500);
    }
}

function find_by_id(array $rows, string $id): ?array
{
    foreach ($rows as $row) {
        if ((string)($row['id'] ?? '') === $id) {
            return $row;
        }
    }
    return null;
}

function find_index(array $rows, string $id): ?int
{
    foreach ($rows as $i => $row) {
        if ((string)($row['id'] ?? '') === $id) {
            return (int)$i;
        }
    }
    return null;
}

$data = load_data($dataFile);
$loggedIn = !empty($_SESSION['admin_logged_in']);
$page = (string)($_GET['page'] ?? 'dashboard');
if (!in_array($page, ['dashboard', 'servers', 'users', 'user_config', 'logs', 'login'], true)) {
    $page = 'dashboard';
}

/* ------------------------------------------------------------------ */
/* WireGuard config builders                                           */
/* ------------------------------------------------------------------ */

function build_client_conf(array $user, ?array $server, array $config): string
{
    $dns = (string)($server['dns'] ?? $config['default_dns'] ?? '1.1.1.1');
    $mtu = (int)($server['mtu'] ?? $config['default_mtu'] ?? 1420);
    $port = (int)($server['port'] ?? $config['default_port'] ?? 51820);
    $host = (string)($server['endpoint'] ?? 'YOUR_SERVER_HOST');
    $endpointHost = (str_contains($host, ':') && !str_starts_with($host, '[')) ? '[' . $host . ']' : $host;
    $private = (string)($user['client_private_key'] ?? '');
    $serverPub = (string)($server['server_public_key'] ?? '');

    $lines = [
        '# ' . (string)$user['name'] . ' — generated by Secure VPN Panel PHP v' . PANEL_VERSION,
        '[Interface]',
        'PrivateKey = ' . ($private !== '' ? $private : 'REPLACE_WITH_CLIENT_PRIVATE_KEY'),
        'Address = ' . (string)($user['client_address'] ?? '10.8.0.2/32'),
        'DNS = ' . $dns,
        'MTU = ' . $mtu,
        '',
        '[Peer]',
        'PublicKey = ' . ($serverPub !== '' ? $serverPub : 'REPLACE_WITH_SERVER_PUBLIC_KEY'),
    ];
    if (!empty($user['preshared_key'])) {
        $lines[] = 'PresharedKey = ' . (string)$user['preshared_key'];
    }
    $lines[] = 'Endpoint = ' . $endpointHost . ':' . $port;
    $lines[] = 'AllowedIPs = ' . (string)($server['allowed_ips'] ?? $config['default_allowed_ips'] ?? '0.0.0.0/0, ::/0');
    $lines[] = 'PersistentKeepalive = 25';
    return implode("\n", $lines) . "\n";
}

function build_server_peer(array $user): string
{
    $lines = [
        '[Peer]',
        '# ' . (string)$user['name'] . ' (status: ' . (string)($user['status'] ?? 'active')
            . ', expiry: ' . ((string)($user['expiry_date'] ?? '') ?: 'none') . ')',
        'PublicKey = ' . ((string)($user['client_public_key'] ?? '') ?: 'REPLACE_WITH_CLIENT_PUBLIC_KEY'),
    ];
    if (!empty($user['preshared_key'])) {
        $lines[] = 'PresharedKey = ' . (string)$user['preshared_key'];
    }
    $lines[] = 'AllowedIPs = ' . (string)($user['client_address'] ?? '10.8.0.2/32');
    return implode("\n", $lines) . "\n";
}

/* ------------------------------------------------------------------ */
/* POST handling (every form is CSRF-checked)                          */
/* ------------------------------------------------------------------ */

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_check();
    $action = (string)($_POST['action'] ?? '');

    /* ---- Login (session-based rate limit + delay) ---- */
    if ($action === 'login') {
        if ($loggedIn) {
            redirect('dashboard');
        }
        $lockedUntil = (int)($_SESSION['login_locked_until'] ?? 0);
        if ($lockedUntil > time()) {
            $wait = (int)ceil(($lockedUntil - time()) / 60);
            flash('error', 'Too many failed attempts. Try again in about ' . $wait . ' minute(s). / تلاش‌های ناموفق زیاد است؛ کمی صبر کنید.');
            redirect('login');
        }
        $username = post_str('username', 100);
        $password = (string)($_POST['password'] ?? '');
        $userOk = hash_equals($adminUser, $username);
        $passOk = $hashIsValid && password_verify($password, $adminHash);

        if ($userOk && $passOk) {
            unset($_SESSION['login_attempts'], $_SESSION['login_locked_until']);
            session_regenerate_id(true);
            $_SESSION['csrf'] = bin2hex(random_bytes(32));
            $_SESSION['admin_logged_in'] = true;
            $_SESSION['admin_name'] = $adminUser;
            add_log($data, 'login', 'login_success', $username);
            save_data($dataFile, $data);
            flash('success', 'Welcome. / خوش آمدید.');
            redirect('dashboard');
        }

        $attempts = (int)($_SESSION['login_attempts'] ?? 0) + 1;
        $_SESSION['login_attempts'] = $attempts;
        add_log($data, 'login', 'login_failed', 'username: ' . $username);
        save_data($dataFile, $data);
        // Increasing delay slows guessing. Note: this counter is
        // session-based, so it is a speed bump, not a full defence —
        // use a strong password, HTTPS and (ideally) server-side
        // rate limiting / fail2ban as well. See README.md.
        sleep(min($attempts, 3));
        if ($attempts >= 5) {
            $_SESSION['login_locked_until'] = time() + 300;
            $_SESSION['login_attempts'] = 0;
            flash('error', 'Too many failed attempts. Locked for 5 minutes. / به‌علت تلاش‌های ناموفق، ۵ دقیقه قفل شد.');
        } elseif (!$hashIsValid) {
            flash('error', 'Admin password hash is not set in config.php yet. See README.md.');
        } else {
            flash('error', 'Invalid username or password. / نام کاربری یا رمز عبور اشتباه است.');
        }
        redirect('login');
    }

    /* ---- Everything below requires login ---- */
    if (!$loggedIn) {
        flash('error', 'Please log in first. / ابتدا وارد شوید.');
        redirect('login');
    }

    if ($action === 'logout') {
        add_log($data, 'login', 'logout', (string)($_SESSION['admin_name'] ?? ''));
        save_data($dataFile, $data);
        $_SESSION = [];
        if (ini_get('session.use_cookies')) {
            $p = session_get_cookie_params();
            setcookie(session_name(), '', [
                'expires' => time() - 42000,
                'path' => $p['path'],
                'domain' => $p['domain'],
                'secure' => $p['secure'],
                'httponly' => $p['httponly'],
                'samesite' => 'Lax',
            ]);
        }
        session_destroy();
        header('Location: index.php?page=login');
        exit;
    }

    /* ---- Servers CRUD ---- */
    if ($action === 'server_save') {
        $id = post_str('id', 64);
        $row = [
            'name' => post_str('name', 100),
            'endpoint' => post_str('endpoint', 255),
            'port' => filter_var($_POST['port'] ?? null, FILTER_VALIDATE_INT),
            'dns' => post_str('dns', 255),
            'mtu' => filter_var($_POST['mtu'] ?? null, FILTER_VALIDATE_INT),
            'server_public_key' => post_str('server_public_key', 100),
            'allowed_ips' => post_str('allowed_ips', 255),
            'notes' => post_str('notes', 1000),
        ];
        $errors = [];
        if ($row['name'] === '') {
            $errors[] = 'Server name is required.';
        }
        if ($row['endpoint'] === '' || preg_match('/\s|\//', $row['endpoint'])) {
            $errors[] = 'Endpoint must be a hostname or IP without spaces (no port, no path).';
        }
        if ($row['port'] === false || $row['port'] < 1 || $row['port'] > 65535) {
            $errors[] = 'Port must be between 1 and 65535.';
        }
        if ($row['mtu'] === false || $row['mtu'] < 576 || $row['mtu'] > 9000) {
            $errors[] = 'MTU must be between 576 and 9000 (1420 is typical).';
        }
        if (!valid_ip_list($row['dns'])) {
            $errors[] = 'DNS must be a comma-separated list of IP addresses.';
        }
        if ($row['server_public_key'] !== '' && !valid_wg_key($row['server_public_key'])) {
            $errors[] = 'Server public key must be a 44-character base64 WireGuard key.';
        }
        if (!valid_cidr_list($row['allowed_ips'])) {
            $errors[] = 'AllowedIPs must be a CIDR list, e.g. 0.0.0.0/0, ::/0.';
        }
        foreach ($data['servers'] as $existing) {
            if ((string)$existing['id'] !== $id
                && mb_strtolower((string)$existing['name']) === mb_strtolower($row['name'])) {
                $errors[] = 'A server with this name already exists.';
                break;
            }
        }
        if ($errors !== []) {
            $oldPost = $_POST;
            unset($oldPost['csrf']);
            $_SESSION['old'] = $oldPost;
            $_SESSION['old_page'] = 'servers';
            flash('error', implode("\n", $errors));
            redirect('servers', $id !== '' ? ['edit' => $id] : []);
        }
        if ($id !== '' && ($idx = find_index($data['servers'], $id)) !== null) {
            $row['id'] = $id;
            $row['created_at'] = (string)($data['servers'][$idx]['created_at'] ?? now_str());
            $row['updated_at'] = now_str();
            $data['servers'][$idx] = $row;
            add_log($data, 'server', 'server_updated', $row['name']);
            flash('success', 'Server updated. / سرور به‌روزرسانی شد.');
        } else {
            $row['id'] = new_id();
            $row['created_at'] = now_str();
            $row['updated_at'] = now_str();
            $data['servers'][] = $row;
            add_log($data, 'server', 'server_created', $row['name']);
            flash('success', 'Server added. / سرور افزوده شد.');
        }
        if (!save_data($dataFile, $data)) {
            flash('error', 'Could not write the data file. Check folder permissions.');
        }
        redirect('servers');
    }

    if ($action === 'server_delete') {
        $id = post_str('id', 64);
        $server = find_by_id($data['servers'], $id);
        if ($server === null) {
            flash('error', 'Server not found.');
            redirect('servers');
        }
        foreach ($data['users'] as $user) {
            if ((string)($user['server_id'] ?? '') === $id) {
                flash('error', 'This server still has users. Move or delete them first. / این سرور هنوز کاربر دارد.');
                redirect('servers');
            }
        }
        $data['servers'] = array_values(array_filter(
            $data['servers'],
            static fn(array $s): bool => (string)$s['id'] !== $id
        ));
        add_log($data, 'server', 'server_deleted', (string)$server['name']);
        save_data($dataFile, $data);
        flash('success', 'Server deleted. / سرور حذف شد.');
        redirect('servers');
    }

    /* ---- Users / clients CRUD ---- */
    if ($action === 'user_save') {
        $id = post_str('id', 64);
        $trafficRaw = trim((string)($_POST['traffic_limit_gb'] ?? ''));
        $row = [
            'name' => post_str('name', 100),
            'server_id' => post_str('server_id', 64),
            'expiry_date' => post_str('expiry_date', 10),
            'traffic_limit_gb' => $trafficRaw === '' ? null : filter_var($trafficRaw, FILTER_VALIDATE_FLOAT),
            'device_limit' => filter_var($_POST['device_limit'] ?? null, FILTER_VALIDATE_INT),
            'status' => post_str('status', 20),
            'client_address' => post_str('client_address', 255),
            'client_public_key' => post_str('client_public_key', 100),
            'client_private_key' => post_str('client_private_key', 100),
            'preshared_key' => post_str('preshared_key', 100),
            'notes' => post_str('notes', 1000),
        ];
        $errors = [];
        if ($row['name'] === '') {
            $errors[] = 'User name is required.';
        }
        if (find_by_id($data['servers'], $row['server_id']) === null) {
            $errors[] = 'Please choose an existing server (add one first if the list is empty).';
        }
        if ($row['expiry_date'] !== '') {
            $dt = DateTimeImmutable::createFromFormat('Y-m-d', $row['expiry_date']);
            if ($dt === false || $dt->format('Y-m-d') !== $row['expiry_date']) {
                $errors[] = 'Expiry date must be a valid date (YYYY-MM-DD) or empty.';
            }
        }
        if ($row['traffic_limit_gb'] === false || ($row['traffic_limit_gb'] !== null && $row['traffic_limit_gb'] < 0)) {
            $errors[] = 'Traffic limit must be a number of GB (empty = unlimited record).';
        }
        if ($row['device_limit'] === false || $row['device_limit'] < 1 || $row['device_limit'] > 100) {
            $errors[] = 'Device limit must be between 1 and 100.';
        }
        if (!in_array($row['status'], ['active', 'disabled'], true)) {
            $errors[] = 'Status must be active or disabled.';
        }
        if (!valid_cidr_list($row['client_address'])) {
            $errors[] = 'Client address must be CIDR, e.g. 10.8.0.2/32.';
        }
        foreach (['client_public_key' => 'Client public key', 'client_private_key' => 'Client private key', 'preshared_key' => 'Preshared key'] as $field => $label) {
            if ($row[$field] !== '' && !valid_wg_key($row[$field])) {
                $errors[] = $label . ' must be a 44-character base64 WireGuard key (or empty).';
            }
        }
        foreach ($data['users'] as $existing) {
            if ((string)$existing['id'] !== $id
                && (string)($existing['server_id'] ?? '') === $row['server_id']
                && mb_strtolower((string)$existing['name']) === mb_strtolower($row['name'])) {
                $errors[] = 'A user with this name already exists on that server.';
                break;
            }
        }
        if ($errors !== []) {
            $oldPost = $_POST;
            // Never keep secret keys (or the CSRF token) in the session.
            unset($oldPost['csrf'], $oldPost['client_private_key'], $oldPost['preshared_key']);
            $_SESSION['old'] = $oldPost;
            $_SESSION['old_page'] = 'users';
            flash('error', implode("\n", $errors));
            redirect('users', $id !== '' ? ['edit' => $id] : []);
        }
        if ($id !== '' && ($idx = find_index($data['users'], $id)) !== null) {
            // Blank key fields on edit keep the stored keys, so editing
            // a user never wipes keys by accident.
            foreach (['client_public_key', 'client_private_key', 'preshared_key'] as $field) {
                if ($row[$field] === '') {
                    $row[$field] = (string)($data['users'][$idx][$field] ?? '');
                }
            }
            $row['id'] = $id;
            $row['created_at'] = (string)($data['users'][$idx]['created_at'] ?? now_str());
            $row['updated_at'] = now_str();
            $data['users'][$idx] = $row;
            add_log($data, 'user', 'user_updated', $row['name']);
            flash('success', 'User updated. / کاربر به‌روزرسانی شد.');
        } else {
            $row['id'] = new_id();
            $row['created_at'] = now_str();
            $row['updated_at'] = now_str();
            $data['users'][] = $row;
            add_log($data, 'user', 'user_created', $row['name']);
            flash('success', 'User added. / کاربر افزوده شد.');
        }
        if (!save_data($dataFile, $data)) {
            flash('error', 'Could not write the data file. Check folder permissions.');
        }
        redirect('users');
    }

    if ($action === 'user_delete') {
        $id = post_str('id', 64);
        $user = find_by_id($data['users'], $id);
        if ($user === null) {
            flash('error', 'User not found.');
            redirect('users');
        }
        $data['users'] = array_values(array_filter(
            $data['users'],
            static fn(array $u): bool => (string)$u['id'] !== $id
        ));
        add_log($data, 'user', 'user_deleted', (string)$user['name']);
        save_data($dataFile, $data);
        flash('success', 'User deleted. Remember to remove its [Peer] block on the server. / کاربر حذف شد.');
        redirect('users');
    }

    if ($action === 'logs_clear') {
        $data['logs'] = [];
        add_log($data, 'system', 'logs_cleared', '');
        save_data($dataFile, $data);
        flash('success', 'Logs cleared. / گزارش‌ها پاک شد.');
        redirect('logs');
    }

    flash('error', 'Unknown action.');
    redirect('dashboard');
}

/* ------------------------------------------------------------------ */
/* Routing guards + .conf download                                     */
/* ------------------------------------------------------------------ */

if (!$loggedIn && $page !== 'login') {
    redirect('login');
}
if ($loggedIn && $page === 'login') {
    redirect('dashboard');
}

if ($loggedIn && $page === 'user_config' && isset($_GET['download'])) {
    $user = find_by_id($data['users'], (string)($_GET['id'] ?? ''));
    if ($user === null) {
        flash('error', 'User not found.');
        redirect('users');
    }
    $server = find_by_id($data['servers'], (string)($user['server_id'] ?? ''));
    $conf = build_client_conf($user, $server, $config);
    add_log($data, 'user', 'config_downloaded', (string)$user['name']);
    save_data($dataFile, $data);
    $safeName = preg_replace('/[^A-Za-z0-9._-]+/', '-', (string)$user['name']) ?: 'client';
    header('Content-Type: text/plain; charset=UTF-8');
    header('Content-Disposition: attachment; filename="' . trim($safeName, '-') . '.conf"');
    echo $conf;
    exit;
}

/* Old form input after a validation error (used once, same page only). */
$old = [];
if (isset($_SESSION['old']) && is_array($_SESSION['old'])
    && ($_SESSION['old_page'] ?? '') === $page) {
    $old = $_SESSION['old'];
}
unset($_SESSION['old'], $_SESSION['old_page']);
$oldVal = static function (string $key, $fallback = '') use ($old) {
    return array_key_exists($key, $old) ? (string)$old[$key] : (string)$fallback;
};

$flashMsg = $_SESSION['flash'] ?? null;
unset($_SESSION['flash']);

/* ------------------------------------------------------------------ */
/* Page data                                                           */
/* ------------------------------------------------------------------ */

$editServer = $page === 'servers' && isset($_GET['edit'])
    ? find_by_id($data['servers'], (string)$_GET['edit']) : null;
$editUser = $page === 'users' && isset($_GET['edit'])
    ? find_by_id($data['users'], (string)$_GET['edit']) : null;
$configUser = $page === 'user_config'
    ? find_by_id($data['users'], (string)($_GET['id'] ?? '')) : null;
$configServer = $configUser !== null
    ? find_by_id($data['servers'], (string)($configUser['server_id'] ?? '')) : null;

$counts = [
    'servers' => count($data['servers']),
    'users' => count($data['users']),
    'active' => 0,
    'disabled' => 0,
    'expired' => 0,
    'expiring' => 0,
];
foreach ($data['users'] as $u) {
    if (($u['status'] ?? '') === 'active') {
        $counts['active']++;
    } else {
        $counts['disabled']++;
    }
    if (is_expired($u)) {
        $counts['expired']++;
    } elseif (!empty($u['expiry_date']) && (string)$u['expiry_date'] <= date('Y-m-d', strtotime('+7 days'))) {
        $counts['expiring']++;
    }
}
?>
<!DOCTYPE html>
<html lang="<?= e($lang) ?>" dir="<?= $lang === 'fa' ? 'rtl' : 'ltr' ?>" data-theme="light">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($panelName) ?> — PHP v<?= e(PANEL_VERSION) ?></title>
<style>
:root{--bg:#f4f6fb;--card:#fff;--text:#17202e;--muted:#5b6b82;--border:#d8e0ec;--accent:#2563eb;--accent-text:#fff;--ok:#e7f6ec;--ok-text:#146c2e;--err:#fdecec;--err-text:#9b1c1c;--warn:#fff4d6;--warn-text:#7a5200;--input:#fff}
html[data-theme="dark"]{--bg:#0e1420;--card:#16202f;--text:#e8eef7;--muted:#9db0c7;--border:#2a3a52;--accent:#3b82f6;--ok:#12351f;--ok-text:#8fe3ab;--err:#3d1616;--err-text:#ffb4b4;--warn:#3a2f10;--warn-text:#ffd97a;--input:#0e1726}
*{box-sizing:border-box}body{margin:0;font-family:system-ui,-apple-system,"Segoe UI",Tahoma,sans-serif;background:var(--bg);color:var(--text)}
a{color:var(--accent)}header{display:flex;flex-wrap:wrap;gap:.6rem;align-items:center;justify-content:space-between;padding:.8rem 1.2rem;background:var(--card);border-bottom:1px solid var(--border)}
header .brand{font-weight:700;font-size:1.05rem}nav{display:flex;flex-wrap:wrap;gap:.4rem;align-items:center}
nav a{padding:.4rem .7rem;border-radius:.5rem;text-decoration:none;color:var(--text);border:1px solid var(--border)}
nav a.on{background:var(--accent);color:var(--accent-text);border-color:var(--accent)}
main{max-width:1100px;margin:0 auto;padding:1.2rem}.card{background:var(--card);border:1px solid var(--border);border-radius:.8rem;padding:1rem 1.2rem;margin-bottom:1rem}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:.8rem}.stat{font-size:2rem;font-weight:700}.muted{color:var(--muted)}
table{width:100%;border-collapse:collapse}th,td{padding:.5rem;border-bottom:1px solid var(--border);text-align:start;vertical-align:top}
label{display:block;margin:.6rem 0 .25rem;font-weight:600}input,select,textarea{width:100%;padding:.55rem;border:1px solid var(--border);border-radius:.5rem;background:var(--input);color:var(--text)}
.form-grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:0 1rem}
button,.btn{display:inline-block;padding:.5rem .9rem;border:1px solid var(--border);border-radius:.5rem;background:var(--card);color:var(--text);cursor:pointer;text-decoration:none;font-size:.95rem}
button.primary,.btn.primary{background:var(--accent);color:var(--accent-text);border-color:var(--accent)}
button.danger{color:var(--err-text);border-color:var(--err-text)}form.inline{display:inline}
.flash{padding:.7rem 1rem;border-radius:.6rem;margin-bottom:1rem}.flash.success{background:var(--ok);color:var(--ok-text)}
.flash.error{background:var(--err);color:var(--err-text)}.flash.warn{background:var(--warn);color:var(--warn-text)}
.badge{padding:.1rem .5rem;border-radius:1rem;border:1px solid var(--border);font-size:.85rem}
pre{background:var(--bg);border:1px solid var(--border);border-radius:.6rem;padding:1rem;overflow:auto;direction:ltr;text-align:left}
.login-wrap{max-width:420px;margin:8vh auto}.small{font-size:.88rem}footer{text-align:center;color:var(--muted);padding:1.5rem}
</style>
<script>
(function(){try{var t=localStorage.getItem('svp-theme');if(t){document.documentElement.dataset.theme=t;}
else if(window.matchMedia&&matchMedia('(prefers-color-scheme: dark)').matches){document.documentElement.dataset.theme='dark';}}catch(e){}})();
</script>
</head>
<body>
<header>
  <div class="brand">🔐 <?= e($panelName) ?> <span class="muted small">PHP v<?= e(PANEL_VERSION) ?></span></div>
  <nav>
    <?php if ($loggedIn): ?>
      <a href="index.php?page=dashboard" class="<?= $page === 'dashboard' ? 'on' : '' ?>"><?= e(t('dashboard')) ?></a>
      <a href="index.php?page=servers" class="<?= $page === 'servers' ? 'on' : '' ?>"><?= e(t('servers')) ?></a>
      <a href="index.php?page=users" class="<?= in_array($page, ['users', 'user_config'], true) ? 'on' : '' ?>"><?= e(t('users')) ?></a>
      <a href="index.php?page=logs" class="<?= $page === 'logs' ? 'on' : '' ?>"><?= e(t('logs')) ?></a>
      <form class="inline" method="post" action="index.php">
        <?= csrf_field() ?><input type="hidden" name="action" value="logout">
        <button type="submit"><?= e(t('logout')) ?></button>
      </form>
    <?php endif; ?>
    <a href="index.php?page=<?= e($page) ?>&amp;lang=<?= $lang === 'fa' ? 'en' : 'fa' ?>"><?= $lang === 'fa' ? 'English' : 'فارسی' ?></a>
    <button type="button" id="themeToggle"><?= e(t('dark')) ?></button>
  </nav>
</header>
<main>
<?php if (is_array($flashMsg)): ?>
  <div class="flash <?= e($flashMsg['type'] ?? 'success') ?>"><?= nl2br(e($flashMsg['msg'] ?? '')) ?></div>
<?php endif; ?>
<?php if (!$isHttps): ?>
  <div class="flash warn">⚠ Not on HTTPS — logins and keys can be intercepted. Enable HTTPS. / اتصال HTTPS نیست؛ حتماً فعالش کنید.</div>
<?php endif; ?>

<?php if ($page === 'login'): ?>
  <div class="card login-wrap">
    <h1><?= e(t('login')) ?></h1>
    <?php if (!$hashIsValid): ?>
      <div class="flash warn">Admin password hash is not set in <code>config.php</code> yet — login is disabled until you set it (see README.md). / هش رمز عبور هنوز در config.php تنظیم نشده است.</div>
    <?php endif; ?>
    <form method="post" action="index.php">
      <?= csrf_field() ?>
      <input type="hidden" name="action" value="login">
      <label for="username"><?= e(t('username')) ?></label>
      <input id="username" name="username" autocomplete="username" required>
      <label for="password"><?= e(t('password')) ?></label>
      <input id="password" name="password" type="password" autocomplete="current-password" required>
      <p><button class="primary" type="submit" style="width:100%"><?= e(t('login')) ?></button></p>
    </form>
  </div>

<?php elseif ($page === 'dashboard'): ?>
  <h1><?= e(t('dashboard')) ?></h1>
  <div class="grid">
    <div class="card"><div class="stat"><?= e($counts['servers']) ?></div><div class="muted"><?= e(t('servers')) ?></div></div>
    <div class="card"><div class="stat"><?= e($counts['users']) ?></div><div class="muted"><?= e(t('users')) ?></div></div>
    <div class="card"><div class="stat"><?= e($counts['active']) ?></div><div class="muted"><?= e(t('active')) ?></div></div>
    <div class="card"><div class="stat"><?= e($counts['disabled']) ?></div><div class="muted"><?= e(t('disabled')) ?></div></div>
    <div class="card"><div class="stat"><?= e($counts['expired']) ?></div><div class="muted"><?= e(t('expired')) ?></div></div>
    <div class="card"><div class="stat"><?= e($counts['expiring']) ?></div><div class="muted">Expiring ≤ 7 days / انقضا تا ۷ روز</div></div>
  </div>
  <div class="card">
    <h2>Quick start / شروع سریع</h2>
    <ol>
      <li>Add a server (endpoint, port, server public key). / یک سرور اضافه کنید.</li>
      <li>Add a user with pasted WireGuard keys (<code>wg genkey</code> — PHP cannot generate X25519 keys natively). / کاربر را با کلیدهای آماده اضافه کنید.</li>
      <li>Open the user's config, download the <code>.conf</code>, and paste the server <code>[Peer]</code> block into your server's WireGuard config yourself — this panel does not control a live VPS. / کانفیگ را دانلود و بخش Peer را خودتان روی سرور اعمال کنید.</li>
    </ol>
  </div>
  <div class="card">
    <h2>Recent activity / فعالیت‌های اخیر</h2>
    <?php $recent = array_slice(array_reverse($data['logs']), 0, 10); ?>
    <?php if ($recent === []): ?><p class="muted">No logs yet.</p>
    <?php else: ?>
    <table><tr><th>Time</th><th>Type</th><th>Action</th><th>Details</th></tr>
    <?php foreach ($recent as $log): ?>
      <tr><td><?= e($log['time'] ?? '') ?></td><td><?= e($log['type'] ?? '') ?></td>
      <td><?= e($log['action'] ?? '') ?></td><td><?= e($log['details'] ?? '') ?></td></tr>
    <?php endforeach; ?>
    </table>
    <?php endif; ?>
  </div>

<?php elseif ($page === 'servers'): ?>
  <h1><?= e(t('servers')) ?></h1>
  <div class="card">
    <h2><?= $editServer !== null ? e(t('edit')) : e(t('add')) ?> — <?= e(t('servers')) ?></h2>
    <form method="post" action="index.php">
      <?= csrf_field() ?>
      <input type="hidden" name="action" value="server_save">
      <input type="hidden" name="id" value="<?= e($oldVal('id', $editServer['id'] ?? '')) ?>">
      <div class="form-grid">
        <div><label><?= e(t('name')) ?> *</label>
          <input name="name" required value="<?= e($oldVal('name', $editServer['name'] ?? '')) ?>"></div>
        <div><label>Endpoint host / IP *</label>
          <input name="endpoint" required placeholder="vpn.example.com" value="<?= e($oldVal('endpoint', $editServer['endpoint'] ?? '')) ?>"></div>
        <div><label>Port / پورت *</label>
          <input name="port" type="number" min="1" max="65535" required value="<?= e($oldVal('port', $editServer['port'] ?? $config['default_port'] ?? 51820)) ?>"></div>
        <div><label>DNS *</label>
          <input name="dns" required value="<?= e($oldVal('dns', $editServer['dns'] ?? $config['default_dns'] ?? '1.1.1.1')) ?>"></div>
        <div><label>MTU *</label>
          <input name="mtu" type="number" min="576" max="9000" required value="<?= e($oldVal('mtu', $editServer['mtu'] ?? $config['default_mtu'] ?? 1420)) ?>"></div>
        <div><label>AllowedIPs *</label>
          <input name="allowed_ips" required value="<?= e($oldVal('allowed_ips', $editServer['allowed_ips'] ?? $config['default_allowed_ips'] ?? '0.0.0.0/0, ::/0')) ?>"></div>
      </div>
      <label>Server public key / کلید عمومی سرور</label>
      <input name="server_public_key" placeholder="44-char base64 (wg pubkey)" value="<?= e($oldVal('server_public_key', $editServer['server_public_key'] ?? '')) ?>">
      <label><?= e(t('notes')) ?></label>
      <textarea name="notes" rows="2"><?= e($oldVal('notes', $editServer['notes'] ?? '')) ?></textarea>
      <p><button class="primary" type="submit"><?= e(t('save')) ?></button>
      <?php if ($editServer !== null): ?><a class="btn" href="index.php?page=servers">Cancel / انصراف</a><?php endif; ?></p>
    </form>
  </div>
  <div class="card">
    <?php if ($data['servers'] === []): ?><p class="muted">No servers yet. / هنوز سروری نیست.</p>
    <?php else: ?>
    <table>
      <tr><th><?= e(t('name')) ?></th><th>Endpoint</th><th>DNS</th><th>MTU</th><th>Users</th><th><?= e(t('actions')) ?></th></tr>
      <?php foreach ($data['servers'] as $server): ?>
        <?php $userCount = 0; foreach ($data['users'] as $u) { if ((string)($u['server_id'] ?? '') === (string)$server['id']) { $userCount++; } } ?>
        <tr>
          <td><strong><?= e($server['name']) ?></strong>
            <?php if (!empty($server['notes'])): ?><div class="muted small"><?= e($server['notes']) ?></div><?php endif; ?></td>
          <td dir="ltr"><?= e($server['endpoint']) ?>:<?= e($server['port']) ?></td>
          <td dir="ltr"><?= e($server['dns']) ?></td>
          <td><?= e($server['mtu']) ?></td>
          <td><?= e($userCount) ?></td>
          <td>
            <a class="btn" href="index.php?page=servers&amp;edit=<?= e(urlencode((string)$server['id'])) ?>"><?= e(t('edit')) ?></a>
            <form class="inline" method="post" action="index.php" data-confirm="Delete this server? / حذف شود؟">
              <?= csrf_field() ?>
              <input type="hidden" name="action" value="server_delete">
              <input type="hidden" name="id" value="<?= e($server['id']) ?>">
              <button class="danger" type="submit"><?= e(t('delete')) ?></button>
            </form>
          </td>
        </tr>
      <?php endforeach; ?>
    </table>
    <?php endif; ?>
  </div>

<?php elseif ($page === 'users'): ?>
  <?php
    $q = trim((string)($_GET['q'] ?? ''));
    $statusFilter = (string)($_GET['status'] ?? '');
    $serverFilter = (string)($_GET['server_id'] ?? '');
    $visibleUsers = array_filter($data['users'], static function (array $u) use ($q, $statusFilter, $serverFilter): bool {
        if ($statusFilter !== '' && ($u['status'] ?? '') !== $statusFilter) {
            return false;
        }
        if ($serverFilter !== '' && (string)($u['server_id'] ?? '') !== $serverFilter) {
            return false;
        }
        if ($q !== '' && mb_stripos((string)$u['name'] . ' ' . (string)($u['notes'] ?? '') . ' ' . (string)($u['client_address'] ?? ''), $q) === false) {
            return false;
        }
        return true;
    });
  ?>
  <h1><?= e(t('users')) ?></h1>
  <div class="card">
    <h2><?= $editUser !== null ? e(t('edit')) : e(t('add')) ?> — <?= e(t('users')) ?></h2>
    <p class="muted small">Keys: paste WireGuard keys generated with <code>wg genkey</code> / <code>wg pubkey</code> / <code>wg genpsk</code> or the web panel — PHP cannot generate X25519 keys natively. On edit, blank key fields keep the stored keys. Private keys you paste are stored in the data file, so protect it. / کلیدها را با wg بسازید و اینجا بچسبانید؛ PHP نمی‌تواند کلید X25519 بسازد.</p>
    <form method="post" action="index.php">
      <?= csrf_field() ?>
      <input type="hidden" name="action" value="user_save">
      <input type="hidden" name="id" value="<?= e($oldVal('id', $editUser['id'] ?? '')) ?>">
      <div class="form-grid">
        <div><label><?= e(t('name')) ?> *</label>
          <input name="name" required value="<?= e($oldVal('name', $editUser['name'] ?? '')) ?>"></div>
        <div><label><?= e(t('servers')) ?> *</label>
          <select name="server_id" required>
            <option value="">—</option>
            <?php foreach ($data['servers'] as $server): ?>
              <option value="<?= e($server['id']) ?>" <?= $oldVal('server_id', $editUser['server_id'] ?? '') === (string)$server['id'] ? 'selected' : '' ?>><?= e($server['name']) ?></option>
            <?php endforeach; ?>
          </select></div>
        <div><label><?= e(t('expiry')) ?></label>
          <input name="expiry_date" type="date" value="<?= e($oldVal('expiry_date', $editUser['expiry_date'] ?? '')) ?>"></div>
        <div><label>Traffic limit GB / حجم (گیگ)</label>
          <input name="traffic_limit_gb" type="number" step="0.01" min="0" placeholder="empty = unlimited" value="<?= e($oldVal('traffic_limit_gb', $editUser['traffic_limit_gb'] ?? '')) ?>"></div>
        <div><label>Device limit / تعداد دستگاه *</label>
          <input name="device_limit" type="number" min="1" max="100" required value="<?= e($oldVal('device_limit', $editUser['device_limit'] ?? 1)) ?>"></div>
        <div><label><?= e(t('status')) ?> *</label>
          <select name="status">
            <option value="active" <?= $oldVal('status', $editUser['status'] ?? 'active') === 'active' ? 'selected' : '' ?>><?= e(t('active')) ?></option>
            <option value="disabled" <?= $oldVal('status', $editUser['status'] ?? '') === 'disabled' ? 'selected' : '' ?>><?= e(t('disabled')) ?></option>
          </select></div>
        <div><label>Client address / آدرس کلاینت *</label>
          <input name="client_address" required placeholder="10.8.0.2/32" value="<?= e($oldVal('client_address', $editUser['client_address'] ?? $config['default_client_address'] ?? '10.8.0.2/32')) ?>"></div>
      </div>
      <label>Client public key / کلید عمومی کلاینت</label>
      <input name="client_public_key" placeholder="44-char base64<?= $editUser !== null && !empty($editUser['client_public_key']) ? ' (stored — leave blank to keep)' : '' ?>" value="<?= e($oldVal('client_public_key', '')) ?>">
      <label>Client private key / کلید خصوصی کلاینت</label>
      <input name="client_private_key" type="password" autocomplete="off" placeholder="44-char base64<?= $editUser !== null && !empty($editUser['client_private_key']) ? ' (stored — leave blank to keep)' : '' ?>" value="">
      <label>Preshared key (optional) / کلید اشتراکی</label>
      <input name="preshared_key" type="password" autocomplete="off" placeholder="44-char base64<?= $editUser !== null && !empty($editUser['preshared_key']) ? ' (stored — leave blank to keep)' : '' ?>" value="">
      <label><?= e(t('notes')) ?></label>
      <textarea name="notes" rows="2"><?= e($oldVal('notes', $editUser['notes'] ?? '')) ?></textarea>
      <p><button class="primary" type="submit"><?= e(t('save')) ?></button>
      <?php if ($editUser !== null): ?><a class="btn" href="index.php?page=users">Cancel / انصراف</a><?php endif; ?></p>
    </form>
  </div>

  <div class="card">
    <form method="get" action="index.php">
      <input type="hidden" name="page" value="users">
      <div class="form-grid">
        <div><label><?= e(t('search')) ?></label><input name="q" value="<?= e($q) ?>"></div>
        <div><label><?= e(t('status')) ?></label>
          <select name="status">
            <option value="">All / همه</option>
            <option value="active" <?= $statusFilter === 'active' ? 'selected' : '' ?>><?= e(t('active')) ?></option>
            <option value="disabled" <?= $statusFilter === 'disabled' ? 'selected' : '' ?>><?= e(t('disabled')) ?></option>
          </select></div>
        <div><label><?= e(t('servers')) ?></label>
          <select name="server_id">
            <option value="">All / همه</option>
            <?php foreach ($data['servers'] as $server): ?>
              <option value="<?= e($server['id']) ?>" <?= $serverFilter === (string)$server['id'] ? 'selected' : '' ?>><?= e($server['name']) ?></option>
            <?php endforeach; ?>
          </select></div>
      </div>
      <p><button type="submit"><?= e(t('search')) ?></button> <a class="btn" href="index.php?page=users">Reset</a></p>
    </form>
    <?php if ($visibleUsers === []): ?><p class="muted">No users found. / کاربری پیدا نشد.</p>
    <?php else: ?>
    <table>
      <tr><th><?= e(t('name')) ?></th><th><?= e(t('servers')) ?></th><th><?= e(t('expiry')) ?></th><th>GB</th><th>Devices</th><th><?= e(t('status')) ?></th><th><?= e(t('actions')) ?></th></tr>
      <?php foreach ($visibleUsers as $user): ?>
        <?php $srv = find_by_id($data['servers'], (string)($user['server_id'] ?? '')); ?>
        <tr>
          <td><strong><?= e($user['name']) ?></strong>
            <div class="muted small" dir="ltr"><?= e($user['client_address'] ?? '') ?></div>
            <?php if (!empty($user['notes'])): ?><div class="muted small"><?= e($user['notes']) ?></div><?php endif; ?></td>
          <td><?= e($srv['name'] ?? '—') ?></td>
          <td><?= e(($user['expiry_date'] ?? '') ?: '—') ?>
            <?php if (is_expired($user)): ?><span class="badge"><?= e(t('expired')) ?></span><?php endif; ?></td>
          <td><?= e($user['traffic_limit_gb'] ?? '∞') ?></td>
          <td><?= e($user['device_limit'] ?? 1) ?></td>
          <td><span class="badge"><?= e(t(($user['status'] ?? '') === 'active' ? 'active' : 'disabled')) ?></span></td>
          <td>
            <a class="btn" href="index.php?page=user_config&amp;id=<?= e(urlencode((string)$user['id'])) ?>"><?= e(t('config')) ?></a>
            <a class="btn" href="index.php?page=users&amp;edit=<?= e(urlencode((string)$user['id'])) ?>"><?= e(t('edit')) ?></a>
            <form class="inline" method="post" action="index.php" data-confirm="Delete this user? / حذف شود؟">
              <?= csrf_field() ?>
              <input type="hidden" name="action" value="user_delete">
              <input type="hidden" name="id" value="<?= e($user['id']) ?>">
              <button class="danger" type="submit"><?= e(t('delete')) ?></button>
            </form>
          </td>
        </tr>
      <?php endforeach; ?>
    </table>
    <?php endif; ?>
  </div>

<?php elseif ($page === 'user_config'): ?>
  <?php if ($configUser === null): ?>
    <div class="card"><p>User not found. <a href="index.php?page=users">Back to users</a></p></div>
  <?php else: ?>
    <h1><?= e(t('config')) ?> — <?= e($configUser['name']) ?></h1>
    <?php if (($configUser['status'] ?? '') !== 'active' || is_expired($configUser)): ?>
      <div class="flash warn">This user is <?= e(($configUser['status'] ?? '') !== 'active' ? 'disabled' : 'expired') ?> — do not add its [Peer] block to the server (remove it if present). / این کاربر غیرفعال یا منقضی است.</div>
    <?php endif; ?>
    <?php if (empty($configUser['client_private_key']) || empty($configUser['client_public_key']) || $configServer === null || empty($configServer['server_public_key'])): ?>
      <div class="flash warn">Some keys are missing, so the config contains REPLACE_WITH_… placeholders. Generate keys with <code>wg genkey</code> / <code>wg pubkey</code> (PHP cannot generate X25519 keys natively) and paste them into the user/server forms. / بعضی کلیدها خالی‌اند و در کانفیگ جایگزین موقت آمده است.</div>
    <?php endif; ?>
    <div class="card">
      <h2>Client .conf / کانفیگ کلاینت</h2>
      <p class="muted small">Server: <?= e($configServer['name'] ?? '—') ?> · <?= e(t('expiry')) ?>: <?= e(($configUser['expiry_date'] ?? '') ?: '—') ?> · Traffic: <?= e($configUser['traffic_limit_gb'] ?? '∞') ?> GB · Devices: <?= e($configUser['device_limit'] ?? 1) ?></p>
      <pre><?= e(build_client_conf($configUser, $configServer, $config)) ?></pre>
      <p>
        <a class="btn primary" href="index.php?page=user_config&amp;id=<?= e(urlencode((string)$configUser['id'])) ?>&amp;download=1"><?= e(t('download')) ?></a>
        <a class="btn" href="index.php?page=users&amp;edit=<?= e(urlencode((string)$configUser['id'])) ?>"><?= e(t('edit')) ?></a>
        <a class="btn" href="index.php?page=users">Back / بازگشت</a>
      </p>
    </div>
    <div class="card">
      <h2>Server [Peer] block / بخش Peer برای سرور</h2>
      <p class="muted small">Paste this into the WireGuard config on your server and reload WireGuard yourself (e.g. <code>wg syncconf wg0 &lt;(wg-quick strip wg0)</code>). This panel cannot control a live VPS from shared hosting. / این بخش را خودتان در کانفیگ سرور قرار دهید؛ پنل به سرور زنده وصل نمی‌شود.</p>
      <pre><?= e(build_server_peer($configUser)) ?></pre>
    </div>
  <?php endif; ?>

<?php elseif ($page === 'logs'): ?>
  <h1><?= e(t('logs')) ?></h1>
  <div class="card">
    <form method="post" action="index.php" data-confirm="Clear all logs? / همه گزارش‌ها پاک شود؟">
      <?= csrf_field() ?>
      <input type="hidden" name="action" value="logs_clear">
      <button class="danger" type="submit">Clear logs / پاک‌کردن گزارش‌ها</button>
    </form>
    <p class="muted small">Actions and login attempts (success + failure) are stored in the data file; the newest 500 entries are kept.</p>
    <?php $logs = array_reverse($data['logs']); ?>
    <?php if ($logs === []): ?><p class="muted">No logs yet.</p>
    <?php else: ?>
    <table>
      <tr><th>Time</th><th>Type</th><th>Action</th><th>Details</th><th>IP</th></tr>
      <?php foreach ($logs as $log): ?>
        <tr><td><?= e($log['time'] ?? '') ?></td><td><?= e($log['type'] ?? '') ?></td>
        <td><?= e($log['action'] ?? '') ?></td><td><?= e($log['details'] ?? '') ?></td>
        <td dir="ltr"><?= e($log['ip'] ?? '') ?></td></tr>
      <?php endforeach; ?>
    </table>
    <?php endif; ?>
  </div>
<?php endif; ?>
</main>
<footer>Secure VPN Panel — PHP edition v<?= e(PANEL_VERSION) ?> · Records + .conf generation only; no live VPS control.</footer>
<script>
document.getElementById('themeToggle').addEventListener('click',function(){
  var next=document.documentElement.dataset.theme==='dark'?'light':'dark';
  document.documentElement.dataset.theme=next;
  try{localStorage.setItem('svp-theme',next);}catch(e){}
});
document.querySelectorAll('form[data-confirm]').forEach(function(f){
  f.addEventListener('submit',function(ev){if(!window.confirm(f.dataset.confirm)){ev.preventDefault();}});
});
</script>
</body>
</html>
