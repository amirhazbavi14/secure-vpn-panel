// Secure VPN Panel - complete Scala client for the agent API.
// JDK standard library only (java.net.http), no dependencies. Scala 3.
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: scala-cli run Status.scala -- health
//   or scalac Status.scala && scala Status health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import java.net.URI
import java.net.http.{HttpClient, HttpRequest, HttpResponse}
import java.nio.charset.StandardCharsets
import java.time.Duration

object Status {
  private val Usage: String =
    """Usage: Status <command> [args]
      |  health | status | peers | logs
      |  add-peer <pubkey> <allowed-ips> [name]
      |  remove-peer <pubkey>
      |  sub <token> [plain|clash|singbox]
      |  --help
      |Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN""".stripMargin

  private val base: String =
    Option(System.getenv("SVP_AGENT_URL")).filter(_.nonEmpty)
      .getOrElse("http://127.0.0.1:8787").replaceAll("/+$", "")
  private val token: String = Option(System.getenv("SVP_AGENT_TOKEN")).getOrElse("")
  private val client: HttpClient = HttpClient.newBuilder()
    .connectTimeout(Duration.ofSeconds(15)).build()

  private def urlEncode(s: String): String = {
    val out = new StringBuilder
    for (b <- s.getBytes(StandardCharsets.UTF_8)) {
      val c = b & 0xff
      if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
          (c >= '0' && c <= '9') || "-_.~".contains(c.toChar))
        out.append(c.toChar)
      else out.append(f"%%$c%02X")
    }
    out.toString
  }

  private def jsonEscape(s: String): String = {
    val out = new StringBuilder
    for (c <- s) c match {
      case '"'  => out.append("\\\"")
      case '\\' => out.append("\\\\")
      case '\n' => out.append("\\n")
      case '\r' => out.append("\\r")
      case '\t' => out.append("\\t")
      case _ if c < 0x20 => out.append(f"\\u${c.toInt}%04x")
      case _ => out.append(c)
    }
    out.toString
  }

  private def request(method: String, path: String, auth: Boolean,
                      payload: Option[String] = None): Int = {
    if (auth && token.isEmpty) {
      System.err.println("error: SVP_AGENT_TOKEN is not set (required for this command)")
      return 2
    }
    val builder = HttpRequest.newBuilder(URI.create(base + path))
      .timeout(Duration.ofSeconds(15))
      .header("Accept", "application/json")
    if (auth) builder.header("Authorization", "Bearer " + token)
    payload match {
      case Some(p) =>
        builder.header("Content-Type", "application/json")
        builder.method(method, HttpRequest.BodyPublishers.ofString(p))
      case None =>
        builder.method(method, HttpRequest.BodyPublishers.noBody())
    }
    val resp =
      try client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
      catch {
        case e: Exception =>
          System.err.println(s"error: cannot reach agent at $base: ${e.getMessage}")
          return 1
      }
    val shown = resp.body().replaceAll("\n$", "")
    val code = resp.statusCode()
    if (code >= 200 && code < 300) {
      if (shown.nonEmpty) println(shown)
      0
    } else {
      System.err.println(s"error: $method ${path.split("\\?")(0)} -> HTTP $code")
      if (shown.nonEmpty) System.err.println(shown)
      1
    }
  }

  def main(args: Array[String]): Unit = {
    if (args.isEmpty || Seq("-h", "--help", "help").contains(args(0))) {
      println(Usage)
      System.exit(if (args.isEmpty) 2 else 0)
    }
    val cmd = args(0)
    val rest = args.tail.toList
    val code: Int = (cmd, rest) match {
      case ("health", Nil) => request("GET", "/api/health", auth = false)
      case ("status" | "peers" | "logs", Nil) =>
        request("GET", s"/api/$cmd", auth = true)
      case ("add-peer", pubkey :: allowed :: tail) if tail.length <= 1 =>
        val namePart = tail.headOption
          .map(n => s""","name":"${jsonEscape(n)}"""").getOrElse("")
        val payload =
          s"""{"public_key":"${jsonEscape(pubkey)}","allowed_ips":"${jsonEscape(allowed)}"$namePart}"""
        request("POST", "/api/peers", auth = true, payload = Some(payload))
      case ("remove-peer", pubkey :: Nil) =>
        request("DELETE", s"/api/peers/${urlEncode(pubkey)}", auth = true)
      case ("sub", tok :: tail) if tail.length <= 1 =>
        val fmt = tail.headOption.getOrElse("plain")
        if (!Seq("plain", "clash", "singbox").contains(fmt)) {
          System.err.println("error: format must be plain, clash or singbox")
          System.exit(2)
        }
        request("GET", s"/sub/${urlEncode(tok)}?format=$fmt", auth = false)
      case _ => -1
    }
    if (code < 0) {
      System.err.println(Usage)
      System.exit(2)
    }
    System.exit(code)
  }
}
