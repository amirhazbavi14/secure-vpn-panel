// Secure VPN Panel — Scala API client example (health + status check).
// Standard library only: java.net.http from the JDK (11+), no dependencies.
// Works with Scala 2.13 and Scala 3.
//
// Usage:
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... scala-cli run Status.scala
//   # or, with the classic runner:  scala Status.scala
//
// SVP_AGENT_URL defaults to http://127.0.0.1:8787. HTTPS URLs work too
// (put the agent behind an HTTPS reverse proxy for remote use).
// Exit code: 0 if both calls return HTTP 200, 1 otherwise.

import java.net.URI
import java.net.http.{HttpClient, HttpRequest, HttpResponse}
import java.time.Duration

object Status {

  /** One GET; prints "<label>: <code> <body>". Returns true on HTTP 200. */
  private def check(
      client: HttpClient,
      label: String,
      url: String,
      token: Option[String]
  ): Boolean =
    try {
      val builder = HttpRequest
        .newBuilder(URI.create(url))
        .timeout(Duration.ofSeconds(15))
        .GET()
      token.filter(_.nonEmpty).foreach { t =>
        builder.header("Authorization", s"Bearer $t")
      }
      val res = client.send(builder.build(), HttpResponse.BodyHandlers.ofString())
      println(s"$label: ${res.statusCode()} ${res.body().trim}")
      res.statusCode() == 200
    } catch {
      case e: Exception =>
        System.err.println(s"$label: ${e.getClass.getSimpleName}: ${e.getMessage}")
        false
    }

  def main(args: Array[String]): Unit = {
    val base = sys.env
      .getOrElse("SVP_AGENT_URL", "http://127.0.0.1:8787")
      .replaceAll("/+$", "")
    val token = sys.env.get("SVP_AGENT_TOKEN")

    val client = HttpClient
      .newBuilder()
      .connectTimeout(Duration.ofSeconds(15))
      .build()

    var ok = check(client, "health", s"$base/api/health", None) // public
    ok = check(client, "status", s"$base/api/status", token) && ok
    if (!ok) sys.exit(1)
  }
}
