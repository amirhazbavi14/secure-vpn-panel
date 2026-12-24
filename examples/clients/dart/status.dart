// Secure VPN Panel - complete Dart client for the agent API.
// Standard library only (dart:io HttpClient, dart:convert).
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: dart run status.dart health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import 'dart:convert';
import 'dart:io';

const usage = 'Usage: dart run status.dart <command> [args]\n'
    '  health | status | peers | logs\n'
    '  add-peer <pubkey> <allowed-ips> [name]\n'
    '  remove-peer <pubkey>\n'
    '  sub <token> [plain|clash|singbox]\n'
    '  --help\n'
    'Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN';

final base = (Platform.environment['SVP_AGENT_URL'] ?? 'http://127.0.0.1:8787')
    .replaceAll(RegExp(r'/+$'), '');
final token = Platform.environment['SVP_AGENT_TOKEN'] ?? '';

Future<int> request(HttpClient client, String method, String path,
    {required bool auth, Map<String, String>? payload}) async {
  if (auth && token.isEmpty) {
    stderr.writeln('error: SVP_AGENT_TOKEN is not set (required for this command)');
    return 2;
  }
  try {
    final req = await client
        .openUrl(method, Uri.parse(base + path))
        .timeout(const Duration(seconds: 15));
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (auth) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (payload != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(payload));
    }
    final resp = await req.close().timeout(const Duration(seconds: 15));
    final body = await resp.transform(utf8.decoder).join();
    var shown = body.replaceAll(RegExp(r'\n$'), '');
    try {
      shown = const JsonEncoder.withIndent('  ').convert(jsonDecode(body));
    } on FormatException {
      // keep raw body
    }
    final code = resp.statusCode;
    if (code >= 200 && code < 300) {
      if (shown.isNotEmpty) stdout.writeln(shown);
      return 0;
    }
    stderr.writeln('error: $method ${path.split('?').first} -> HTTP $code');
    if (shown.isNotEmpty) stderr.writeln(shown);
    return 1;
  } catch (e) {
    stderr.writeln('error: cannot reach agent at $base: $e');
    return 1;
  }
}

Future<void> main(List<String> args) async {
  if (args.isEmpty || ['-h', '--help', 'help'].contains(args.first)) {
    stdout.writeln(usage);
    exitCode = args.isEmpty ? 2 : 0;
    return;
  }
  final cmd = args.first;
  final rest = args.skip(1).toList();
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    int? code;
    if (cmd == 'health' && rest.isEmpty) {
      code = await request(client, 'GET', '/api/health', auth: false);
    } else if (['status', 'peers', 'logs'].contains(cmd) && rest.isEmpty) {
      code = await request(client, 'GET', '/api/$cmd', auth: true);
    } else if (cmd == 'add-peer' && (rest.length == 2 || rest.length == 3)) {
      final payload = {'public_key': rest[0], 'allowed_ips': rest[1]};
      if (rest.length == 3) payload['name'] = rest[2];
      code = await request(client, 'POST', '/api/peers',
          auth: true, payload: payload);
    } else if (cmd == 'remove-peer' && rest.length == 1) {
      code = await request(
          client, 'DELETE', '/api/peers/${Uri.encodeComponent(rest[0])}',
          auth: true);
    } else if (cmd == 'sub' && (rest.length == 1 || rest.length == 2)) {
      final fmt = rest.length == 2 ? rest[1] : 'plain';
      if (!['plain', 'clash', 'singbox'].contains(fmt)) {
        stderr.writeln('error: format must be plain, clash or singbox');
        exitCode = 2;
        return;
      }
      code = await request(client, 'GET',
          '/sub/${Uri.encodeComponent(rest[0])}?format=$fmt',
          auth: false);
    }
    if (code == null) {
      stderr.writeln(usage);
      exitCode = 2;
    } else {
      exitCode = code;
    }
  } finally {
    client.close(force: true);
  }
}
