// Secure VPN Panel - Groovy API client example (status check).
// Uses java.net.http (JDK 11+) and groovy.json.JsonSlurper.
// Usage:
//   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=<token> groovy Status.groovy

import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration
import groovy.json.JsonBuilder
import groovy.json.JsonSlurper

String base = (System.getenv('SVP_AGENT_URL') ?: 'http://127.0.0.1:8787')
        .replaceAll('/+$', '')
String token = System.getenv('SVP_AGENT_TOKEN') ?: ''

HttpClient client = HttpClient.newBuilder()
        .connectTimeout(Duration.ofSeconds(15))
        .build()

Closure<HttpResponse<String>> get = { String path, boolean auth ->
    HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(base + path))
            .timeout(Duration.ofSeconds(15))
            .GET()
    if (auth) {
        builder.header('Authorization', "Bearer ${token}")
    }
    client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
}

try {
    HttpResponse<String> health = get('/api/health', false)
    println "health HTTP ${health.statusCode()}: ${health.body()}"

    if (!token) {
        System.err.println('SVP_AGENT_TOKEN is not set; skipping /api/status.')
        System.exit(2)
    }

    HttpResponse<String> status = get('/api/status', true)
    println "status HTTP ${status.statusCode()}:"
    try {
        Object parsed = new JsonSlurper().parseText(status.body())
        println new JsonBuilder(parsed).toPrettyString()
    } catch (Exception ignored) {
        println status.body()   // not JSON (e.g. a proxy error page)
    }
    System.exit(status.statusCode() == 200 ? 0 : 1)
} catch (Exception e) {
    System.err.println("unreachable: ${e.message}")
    System.exit(1)
}
