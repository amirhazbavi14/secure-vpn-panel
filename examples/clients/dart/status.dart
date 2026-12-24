// Secure VPN Panel — Dart API client example (health + status check).
// Standard library only (dart:io HttpClient).
//
// Usage:
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... dart run status.dart
//
// SVP_AGENT_URL defaults to http://127.0.0.1:8787. HTTPS URLs work too
// (put the agent behind an HTTPS reverse proxy for remote use).
// Exit code: 0 if both calls return HTTP 200, 1 otherwise.
import 'dart:convert';
import 'dart:io';

/// One GET; prints "<label>: <code> <body>". Returns true on HTTP 200.
Future<bool> check(HttpClient client, String label, String url,
    [String? token]) async {
  try {
    final request =
        await client.getUrl(Uri.parse(url)).timeout(const Duration(seconds: 15));
    if (token != null && token.isNotEmpty) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    final response = await request.close().timeout(const Duration(seconds: 15));
    final body = await response.transform(utf8.decoder).join();
    stdout.writeln('$label: ${response.statusCode} ${body.trim()}');
    return response.statusCode == HttpStatus.ok;
  } catch (e) {
    stderr.writeln('$label: $e');
    return false;
  }
}

Future<void> main() async {
  var base = Platform.environment['SVP_AGENT_URL'] ?? 'http://127.0.0.1:8787';
  base = base.replaceAll(RegExp(r'/+$'), '');
  final token = Platform.environment['SVP_AGENT_TOKEN'];

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    var ok = await check(client, 'health', '$base/api/health'); // public
    ok = await check(client, 'status', '$base/api/status', token) && ok;
    exitCode = ok ? 0 : 1;
  } finally {
    client.close(force: true);
  }
}
