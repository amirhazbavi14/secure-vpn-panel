// Secure VPN Panel — Java 11+ API client example (status check).
// Calls GET /api/health (public) and GET /api/status (Bearer token),
// prints both JSON responses, exits 1 on any failure. Stdlib only
// (java.net.http), nothing to install.
//
// Usage: SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> java Status.java
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

public class Status {
    private static final HttpClient CLIENT = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(15)).build();

    private static boolean get(String base, String path, String token) throws Exception {
        HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(base + path))
                .header("Accept", "application/json")
                .timeout(Duration.ofSeconds(15)).GET();
        if (token != null) builder.header("Authorization", "Bearer " + token);
        HttpResponse<String> res = CLIENT.send(builder.build(),
                HttpResponse.BodyHandlers.ofString());
        System.out.println("GET " + path + " -> " + res.statusCode());
        System.out.println(res.body());
        return res.statusCode() == 200;
    }

    public static void main(String[] args) {
        String base = System.getenv().getOrDefault("SVP_AGENT_URL", "http://127.0.0.1:8787")
                .replaceAll("/+$", "");
        String token = System.getenv().getOrDefault("SVP_AGENT_TOKEN", "");
        if (token.isEmpty())
            System.err.println("warning: SVP_AGENT_TOKEN is not set; /api/status will fail");
        try {
            boolean healthOk = get(base, "/api/health", null);
            boolean statusOk = get(base, "/api/status", token);
            if (!healthOk || !statusOk) System.exit(1);
        } catch (Exception e) {
            System.err.println("error: cannot reach agent at " + base + ": " + e.getMessage());
            System.exit(1);
        }
    }
}
