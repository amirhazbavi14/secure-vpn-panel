// Secure VPN Panel — Kotlin/JVM API client example (status check).
// Calls GET /api/health (public) and GET /api/status (Bearer token),
// prints both JSON responses, exits 1 on any failure. Stdlib only
// (java.net.http from the JDK), no dependencies.
//
// Usage: SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> kotlin Status.kt
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration
import kotlin.system.exitProcess

private val client: HttpClient = HttpClient.newBuilder()
    .connectTimeout(Duration.ofSeconds(15)).build()

private fun get(base: String, path: String, token: String?): Boolean {
    val builder = HttpRequest.newBuilder(URI.create(base + path))
        .header("Accept", "application/json")
        .timeout(Duration.ofSeconds(15)).GET()
    if (token != null) builder.header("Authorization", "Bearer $token")
    val res = client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
    println("GET $path -> ${res.statusCode()}")
    println(res.body())
    return res.statusCode() == 200
}

fun main() {
    val base = (System.getenv("SVP_AGENT_URL") ?: "http://127.0.0.1:8787").trimEnd('/')
    val token = System.getenv("SVP_AGENT_TOKEN") ?: ""
    if (token.isEmpty())
        System.err.println("warning: SVP_AGENT_TOKEN is not set; /api/status will fail")
    try {
        val healthOk = get(base, "/api/health", null)
        val statusOk = get(base, "/api/status", token)
        if (!healthOk || !statusOk) exitProcess(1)
    } catch (e: Exception) {
        System.err.println("error: cannot reach agent at $base: ${e.message}")
        exitProcess(1)
    }
}
