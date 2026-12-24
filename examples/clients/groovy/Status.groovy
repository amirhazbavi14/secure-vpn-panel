// Secure VPN Panel - complete Groovy client for the agent API.
// JDK standard library only (java.net.http), no grapes/dependencies.
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: groovy Status.groovy health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.nio.charset.StandardCharsets
import java.time.Duration

USAGE = '''Usage: groovy Status.groovy <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN'''

base = (System.getenv('SVP_AGENT_URL') ?: 'http://127.0.0.1:8787').replaceAll('/+$', '')
token = System.getenv('SVP_AGENT_TOKEN') ?: ''
client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(15)).build()

String urlEncode(String s) {
    StringBuilder out = new StringBuilder()
    for (byte b : s.getBytes(StandardCharsets.UTF_8)) {
        int c = b & 0xff
        if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122) ||
                (c >= 48 && c <= 57) || '-_.~'.contains(String.valueOf((char) c))) {
            out.append((char) c)
        } else {
            out.append(String.format('%%%02X', c))
        }
    }
    out.toString()
}

String jsonEscape(String s) {
    s.replace('\\', '\\\\').replace('"', '\\"')
     .replace('\n', '\\n').replace('\r', '\\r').replace('\t', '\\t')
}

int request(String method, String path, boolean auth, String payload = null) {
    if (auth && token.isEmpty()) {
        System.err.println('error: SVP_AGENT_TOKEN is not set (required for this command)')
        return 2
    }
    HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(base + path))
            .timeout(Duration.ofSeconds(15))
            .header('Accept', 'application/json')
    if (auth) builder.header('Authorization', 'Bearer ' + token)
    if (payload != null) {
        builder.header('Content-Type', 'application/json')
        builder.method(method, HttpRequest.BodyPublishers.ofString(payload))
    } else {
        builder.method(method, HttpRequest.BodyPublishers.noBody())
    }
    HttpResponse<String> resp
    try {
        resp = client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
    } catch (Exception e) {
        System.err.println("error: cannot reach agent at ${base}: ${e.message}")
        return 1
    }
    String shown = resp.body().replaceAll('\n$', '')
    int code = resp.statusCode()
    if (code >= 200 && code < 300) {
        if (!shown.isEmpty()) println shown
        return 0
    }
    System.err.println("error: ${method} ${path.split('\\?')[0]} -> HTTP ${code}")
    if (!shown.isEmpty()) System.err.println(shown)
    1
}

if (args.length == 0 || args[0] in ['-h', '--help', 'help']) {
    println USAGE
    System.exit(args.length == 0 ? 2 : 0)
}
String cmd = args[0]
List<String> rest = args.length > 1 ? args[1..-1] as List<String> : []
int code = -1
switch (cmd) {
    case 'health':
        if (rest.isEmpty()) code = request('GET', '/api/health', false)
        break
    case ['status', 'peers', 'logs']:
        if (rest.isEmpty()) code = request('GET', "/api/${cmd}", true)
        break
    case 'add-peer':
        if (rest.size() in [2, 3]) {
            String payload = "{\"public_key\":\"${jsonEscape(rest[0])}\"," +
                    "\"allowed_ips\":\"${jsonEscape(rest[1])}\""
            if (rest.size() == 3) payload += ",\"name\":\"${jsonEscape(rest[2])}\""
            payload += '}'
            code = request('POST', '/api/peers', true, payload)
        }
        break
    case 'remove-peer':
        if (rest.size() == 1)
            code = request('DELETE', "/api/peers/${urlEncode(rest[0])}", true)
        break
    case 'sub':
        if (rest.size() in [1, 2]) {
            String fmt = rest.size() == 2 ? rest[1] : 'plain'
            if (!(fmt in ['plain', 'clash', 'singbox'])) {
                System.err.println('error: format must be plain, clash or singbox')
                System.exit(2)
            }
            code = request('GET', "/sub/${urlEncode(rest[0])}?format=${fmt}", false)
        }
        break
}
if (code < 0) {
    System.err.println(USAGE)
    System.exit(2)
}
System.exit(code)
