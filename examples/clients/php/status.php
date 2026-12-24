<?php
/**
 * Secure VPN Panel — PHP API client example.
 * Calls GET /api/health (public) and GET /api/status (Bearer token),
 * prints both JSON responses, exits 1 on any failure. Stdlib only:
 * uses a stream context + file_get_contents, no extensions needed
 * (allow_url_fopen must be enabled, which is the default).
 *
 * Usage:
 *   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> php status.php
 */

$base = rtrim(getenv('SVP_AGENT_URL') ?: 'http://127.0.0.1:8787', '/');
$token = getenv('SVP_AGENT_TOKEN') ?: '';

function get(string $base, string $path, array $headers = []): bool
{
    $lines = ['Accept: application/json'];
    foreach ($headers as $name => $value) {
        $lines[] = "$name: $value";
    }
    $context = stream_context_create([
        'http' => [
            'method' => 'GET',
            'header' => implode("\r\n", $lines),
            'timeout' => 15,
            'ignore_errors' => true, // still read the body on 401/404/...
        ],
    ]);
    $body = @file_get_contents($base . $path, false, $context);
    if ($body === false) {
        fwrite(STDERR, "error: cannot reach agent at $base$path\n");
        return false;
    }
    $statusLine = $http_response_header[0] ?? 'HTTP/1.1 0';
    preg_match('#\s(\d{3})\s#', $statusLine, $m);
    $code = isset($m[1]) ? (int) $m[1] : 0;
    echo "GET $path -> $code\n";
    $decoded = json_decode($body, true);
    echo ($decoded === null && json_last_error() !== JSON_ERROR_NONE)
        ? $body . "\n"
        : json_encode($decoded, JSON_PRETTY_PRINT) . "\n";
    return $code === 200;
}

if ($token === '') {
    fwrite(STDERR, "warning: SVP_AGENT_TOKEN is not set; /api/status will fail\n");
}
$healthOk = get($base, '/api/health');
$statusOk = get($base, '/api/status', ['Authorization' => "Bearer $token"]);
exit(($healthOk && $statusOk) ? 0 : 1);
