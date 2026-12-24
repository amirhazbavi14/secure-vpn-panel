<?php
declare(strict_types=1);
/**
 * Secure VPN Panel - complete PHP client for the agent API.
 * No extensions required beyond the standard stream wrapper
 * (allow_url_fopen); uses stream_context_create, not cURL.
 * Subcommands: health, status, peers, logs,
 *   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
 *   sub <token> [plain|clash|singbox], --help
 * Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
 * (Bearer for /api/* except public health; never printed).
 * Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
 */
$base = rtrim(getenv('SVP_AGENT_URL') ?: 'http://127.0.0.1:8787', '/');
$token = getenv('SVP_AGENT_TOKEN') ?: '';
$usage = "Usage: php status.php <command> [args]\n"
    . "  health | status | peers | logs\n"
    . "  add-peer <pubkey> <allowed-ips> [name]\n"
    . "  remove-peer <pubkey>\n"
    . "  sub <token> [plain|clash|singbox]\n"
    . "  --help\n"
    . "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN\n";

function request(string $method, string $path, bool $auth, ?array $payload = null): int
{
    global $base, $token;
    if ($auth && $token === '') {
        fwrite(STDERR, "error: SVP_AGENT_TOKEN is not set (required for this command)\n");
        return 2;
    }
    $headers = ['Accept: application/json'];
    if ($auth) {
        $headers[] = 'Authorization: Bearer ' . $token;
    }
    $opts = [
        'method' => $method,
        'header' => implode("\r\n", $headers),
        'timeout' => 15,
        'ignore_errors' => true, // we report non-2xx ourselves
    ];
    if ($payload !== null) {
        $opts['header'] .= "\r\nContent-Type: application/json";
        $opts['content'] = json_encode($payload);
    }
    $ctx = stream_context_create(['http' => $opts]);
    $body = @file_get_contents($base . $path, false, $ctx);
    if ($body === false || !isset($http_response_header[0])) {
        fwrite(STDERR, "error: cannot reach agent at {$base}\n");
        return 1;
    }
    preg_match('#\s(\d{3})\s#', $http_response_header[0], $m);
    $code = (int)($m[1] ?? 0);
    $shown = rtrim($body, "\n");
    $decoded = json_decode($body, true);
    if (json_last_error() === JSON_ERROR_NONE) {
        $shown = json_encode($decoded, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES);
    }
    if ($code >= 200 && $code < 300) {
        if ($shown !== '') echo $shown, "\n";
        return 0;
    }
    $clean = strtok($path, '?');
    fwrite(STDERR, "error: {$method} {$clean} -> HTTP {$code}\n");
    if ($shown !== '') fwrite(STDERR, $shown . "\n");
    return 1;
}

$args = array_slice($argv, 1);
$cmd = $args[0] ?? null;
if ($cmd === null || in_array($cmd, ['-h', '--help', 'help'], true)) {
    echo $usage;
    exit($cmd === null ? 2 : 0);
}
$rest = array_slice($args, 1);
switch (true) {
    case $cmd === 'health' && $rest === []:
        exit(request('GET', '/api/health', false));
    case in_array($cmd, ['status', 'peers', 'logs'], true) && $rest === []:
        exit(request('GET', '/api/' . $cmd, true));
    case $cmd === 'add-peer' && (count($rest) === 2 || count($rest) === 3):
        $payload = ['public_key' => $rest[0], 'allowed_ips' => $rest[1]];
        if (count($rest) === 3) $payload['name'] = $rest[2];
        exit(request('POST', '/api/peers', true, $payload));
    case $cmd === 'remove-peer' && count($rest) === 1:
        exit(request('DELETE', '/api/peers/' . rawurlencode($rest[0]), true));
    case $cmd === 'sub' && (count($rest) === 1 || count($rest) === 2):
        $fmt = $rest[1] ?? 'plain';
        if (!in_array($fmt, ['plain', 'clash', 'singbox'], true)) {
            fwrite(STDERR, "error: format must be plain, clash or singbox\n");
            exit(2);
        }
        exit(request('GET', '/sub/' . rawurlencode($rest[0]) . '?format=' . $fmt, false));
    default:
        fwrite(STDERR, $usage);
        exit(2);
}
