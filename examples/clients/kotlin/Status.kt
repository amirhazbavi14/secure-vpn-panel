// Secure VPN Panel - complete Kotlin/JVM client for the agent API.
// JDK standard library only (java.net.http interop), no dependencies.
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Build & run: kotlinc Status.kt -include-runtime -d status.jar
//              java -jar status.jar health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.time.Duration
import kotlin.system.exitProcess

private const val USAGE = """Usage: Status <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"""

private val base: String =
    (System.getenv("SVP_AGENT_URL")?.takeIf { it.isNotEmpty() }
        ?: "http://127.0.0.1:8787").trimEnd('/')
private val token: String = System.getenv("SVP_AGENT_TOKEN") ?: ""
private val client: HttpClient = HttpClient.newBuilder()
    .connectTimeout(Duration.ofSeconds(15)).build()

private fun urlEncode(s: String): String = buildString {
    for (b in s.toByteArray(Charsets.UTF_8)) {
        val c = b.toInt() and 0xff
        if (c < 128 && (c.toChar().isLetterOrDigit() || c.toChar() in "-_.~")) {
            append(c.toChar())
        } else {
            append("%%%02X".format(c))
        }
    }
}

private fun jsonEscape(s: String): String = buildString {
    for (c in s) {
        when (c) {
            '"' -> append("\\\"")
            '\\' -> append("\\\\")
            '\n' -> append("\\n")
            '\r' -> append("\\r")
            '\t' -> append("\\t")
            else -> if (c.code < 0x20) append("\\u%04x".format(c.code)) else append(c)
        }
    }
}

private fun request(method: String, path: String, auth: Boolean, payload: String? = null): Int {
    if (auth && token.isEmpty()) {
        System.err.println("error: SVP_AGENT_TOKEN is not set (required for this command)")
        return 2
    }
    val builder = HttpRequest.newBuilder(URI.create(base + path))
        .timeout(Duration.ofSeconds(15))
        .header("Accept", "application/json")
    if (auth) builder.header("Authorization", "Bearer $token")
    if (payload != null) {
        builder.header("Content-Type", "application/json")
        builder.method(method, HttpRequest.BodyPublishers.ofString(payload))
    } else {
        builder.method(method, HttpRequest.BodyPublishers.noBody())
    }
    val resp: HttpResponse<String> = try {
        client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
    } catch (e: Exception) {
        System.err.println("error: cannot reach agent at $base: ${e.message}")
        return 1
    }
    val shown = resp.body().removeSuffix("\n")
    val code = resp.statusCode()
    if (code in 200..299) {
        if (shown.isNotEmpty()) println(shown)
        return 0
    }
    System.err.println("error: $method ${path.substringBefore('?')} -> HTTP $code")
    if (shown.isNotEmpty()) System.err.println(shown)
    return 1
}

fun main(args: Array<String>) {
    if (args.isEmpty() || args[0] in listOf("-h", "--help", "help")) {
        println(USAGE)
        exitProcess(if (args.isEmpty()) 2 else 0)
    }
    val cmd = args[0]
    val rest = args.drop(1)
    val code: Int = when {
        cmd == "health" && rest.isEmpty() ->
            request("GET", "/api/health", auth = false)
        cmd in listOf("status", "peers", "logs") && rest.isEmpty() ->
            request("GET", "/api/$cmd", auth = true)
        cmd == "add-peer" && rest.size in 2..3 -> {
            var payload = "{\"public_key\":\"${jsonEscape(rest[0])}\"," +
                "\"allowed_ips\":\"${jsonEscape(rest[1])}\""
            if (rest.size == 3) payload += ",\"name\":\"${jsonEscape(rest[2])}\""
            payload += "}"
            request("POST", "/api/peers", auth = true, payload = payload)
        }
        cmd == "remove-peer" && rest.size == 1 ->
            request("DELETE", "/api/peers/${urlEncode(rest[0])}", auth = true)
        cmd == "sub" && rest.size in 1..2 -> {
            val fmt = rest.getOrElse(1) { "plain" }
            if (fmt !in listOf("plain", "clash", "singbox")) {
                System.err.println("error: format must be plain, clash or singbox")
                exitProcess(2)
            }
            request("GET", "/sub/${urlEncode(rest[0])}?format=$fmt", auth = false)
        }
        else -> -1
    }
    if (code < 0) {
        System.err.println(USAGE)
        exitProcess(2)
    }
    exitProcess(code)
}
