// Secure VPN Panel - complete Java client for the agent API (JDK 11+).
// JDK standard library only (java.net.http). Subcommands: health, status,
// peers, logs, add-peer <pubkey> <allowed-ips> [name],
// remove-peer <pubkey>, sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: java Status.java health   (or javac Status.java && java Status health)
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

public class Status {
    private static final String USAGE = """
            Usage: Status <command> [args]
              health | status | peers | logs
              add-peer <pubkey> <allowed-ips> [name]
              remove-peer <pubkey>
              sub <token> [plain|clash|singbox]
              --help
            Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN""";
    private static String base;
    private static String token;
    private static final HttpClient CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15)).build();

    private static String urlEncode(String s) {
        StringBuilder out = new StringBuilder();
        for (byte b : s.getBytes(StandardCharsets.UTF_8)) {
            int c = b & 0xff;
            if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                    (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
                out.append((char) c);
            } else {
                out.append(String.format("%%%02X", c));
            }
        }
        return out.toString();
    }

    private static String jsonEscape(String s) {
        StringBuilder out = new StringBuilder();
        for (char c : s.toCharArray()) {
            switch (c) {
                case '"' -> out.append("\\\"");
                case '\\' -> out.append("\\\\");
                case '\n' -> out.append("\\n");
                case '\r' -> out.append("\\r");
                case '\t' -> out.append("\\t");
                default -> {
                    if (c < 0x20) out.append(String.format("\\u%04x", (int) c));
                    else out.append(c);
                }
            }
        }
        return out.toString();
    }

    private static int request(String method, String path, boolean auth, String payload) {
        if (auth && token.isEmpty()) {
            System.err.println("error: SVP_AGENT_TOKEN is not set (required for this command)");
            return 2;
        }
        HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(base + path))
                .timeout(Duration.ofSeconds(15))
                .header("Accept", "application/json");
        if (auth) builder.header("Authorization", "Bearer " + token);
        if (payload != null) {
            builder.header("Content-Type", "application/json");
            builder.method(method, HttpRequest.BodyPublishers.ofString(payload));
        } else {
            builder.method(method, HttpRequest.BodyPublishers.noBody());
        }
        HttpResponse<String> resp;
        try {
            resp = CLIENT.send(builder.build(), HttpResponse.BodyHandlers.ofString());
        } catch (Exception e) {
            System.err.println("error: cannot reach agent at " + base + ": " + e.getMessage());
            return 1;
        }
        String shown = resp.body().replaceAll("\n$", "");
        int code = resp.statusCode();
        if (code >= 200 && code < 300) {
            if (!shown.isEmpty()) System.out.println(shown);
            return 0;
        }
        System.err.println("error: " + method + " " + path.split("\\?")[0] + " -> HTTP " + code);
        if (!shown.isEmpty()) System.err.println(shown);
        return 1;
    }

    public static void main(String[] args) {
        String url = System.getenv("SVP_AGENT_URL");
        base = (url == null || url.isEmpty() ? "http://127.0.0.1:8787" : url)
                .replaceAll("/+$", "");
        String t = System.getenv("SVP_AGENT_TOKEN");
        token = t == null ? "" : t;
        if (args.length == 0 || args[0].equals("-h") || args[0].equals("--help")
                || args[0].equals("help")) {
            System.out.println(USAGE);
            System.exit(args.length == 0 ? 2 : 0);
        }
        String cmd = args[0];
        int code = -1;
        switch (cmd) {
            case "health" -> {
                if (args.length == 1) code = request("GET", "/api/health", false, null);
            }
            case "status", "peers", "logs" -> {
                if (args.length == 1) code = request("GET", "/api/" + cmd, true, null);
            }
            case "add-peer" -> {
                if (args.length == 3 || args.length == 4) {
                    String payload = "{\"public_key\":\"" + jsonEscape(args[1]) +
                            "\",\"allowed_ips\":\"" + jsonEscape(args[2]) + "\"" +
                            (args.length == 4
                                    ? ",\"name\":\"" + jsonEscape(args[3]) + "\"" : "") + "}";
                    code = request("POST", "/api/peers", true, payload);
                }
            }
            case "remove-peer" -> {
                if (args.length == 2)
                    code = request("DELETE", "/api/peers/" + urlEncode(args[1]), true, null);
            }
            case "sub" -> {
                if (args.length == 2 || args.length == 3) {
                    String fmt = args.length == 3 ? args[2] : "plain";
                    if (!fmt.equals("plain") && !fmt.equals("clash") && !fmt.equals("singbox")) {
                        System.err.println("error: format must be plain, clash or singbox");
                        System.exit(2);
                    }
                    code = request("GET", "/sub/" + urlEncode(args[1]) + "?format=" + fmt,
                            false, null);
                }
            }
            default -> { }
        }
        if (code < 0) {
            System.err.println(USAGE);
            System.exit(2);
        }
        System.exit(code);
    }
}
