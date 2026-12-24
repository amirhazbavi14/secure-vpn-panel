// Secure VPN Panel — Rust API client example (health + status check).
// Standard library only: raw TcpStream, no crates. Adapted from ../status.rs
// (host/port/path are now parsed from SVP_AGENT_URL, and /api/health is
// checked too).
//
// Plain HTTP only — std has no TLS. That is fine for the default local agent
// (http://127.0.0.1:8787); for a remote agent behind an HTTPS proxy, use a
// real HTTP crate such as reqwest instead.
//
// Build & run:
//   rustc -O status.rs -o status
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... ./status
//
// Exit code: 0 if both calls return HTTP 200, 1 otherwise.
use std::io::{Read, Write};
use std::net::{TcpStream, ToSocketAddrs};
use std::time::Duration;

struct Base {
    host: String,
    port: u16,
    prefix: String, // optional path prefix, e.g. "/svp" (no trailing slash)
}

/// Parse an http://host[:port][/prefix] URL. Returns Err with a message for
/// anything else (https included: std cannot do TLS).
fn parse_base(url: &str) -> Result<Base, String> {
    let rest = url
        .strip_prefix("http://")
        .ok_or_else(|| format!("only http:// URLs are supported (std has no TLS): {url}"))?;
    let (authority, prefix) = match rest.find('/') {
        Some(i) => (&rest[..i], rest[i..].trim_end_matches('/').to_string()),
        None => (rest, String::new()),
    };
    if authority.is_empty() {
        return Err(format!("missing host in SVP_AGENT_URL: {url}"));
    }
    // Split host and port, tolerating [ipv6]:port.
    let (host, port) = if let Some(end) = authority.find(']') {
        let host = &authority[1..end];
        let port = match authority[end + 1..].strip_prefix(':') {
            Some(p) => p.parse().map_err(|_| format!("bad port in {url}"))?,
            None => 80,
        };
        (host.to_string(), port)
    } else if let Some((h, p)) = authority.rsplit_once(':') {
        (
            h.to_string(),
            p.parse().map_err(|_| format!("bad port in {url}"))?,
        )
    } else {
        (authority.to_string(), 80)
    };
    Ok(Base { host, port, prefix })
}

/// One HTTP/1.1 GET. Returns (status_code, body). The agent replies with a
/// Content-Length and we send `Connection: close`, so reading to EOF is the
/// whole response; chunked transfer encoding is not decoded.
fn get(base: &Base, path: &str, token: Option<&str>) -> Result<(u16, String), String> {
    let addr = (base.host.as_str(), base.port)
        .to_socket_addrs()
        .map_err(|e| format!("cannot resolve {}:{}: {e}", base.host, base.port))?
        .next()
        .ok_or_else(|| format!("cannot resolve {}:{}", base.host, base.port))?;
    let mut stream = TcpStream::connect_timeout(&addr, Duration::from_secs(15))
        .map_err(|e| format!("agent unreachable at {addr}: {e}"))?;
    stream
        .set_read_timeout(Some(Duration::from_secs(15)))
        .map_err(|e| e.to_string())?;

    let auth = match token {
        Some(t) if !t.is_empty() => format!("Authorization: Bearer {t}\r\n"),
        _ => String::new(),
    };
    let req = format!(
        "GET {}{} HTTP/1.1\r\nHost: {}:{}\r\n{}Connection: close\r\n\r\n",
        base.prefix, path, base.host, base.port, auth
    );
    stream
        .write_all(req.as_bytes())
        .map_err(|e| format!("sending request: {e}"))?;

    let mut raw = String::new();
    stream
        .read_to_string(&mut raw)
        .map_err(|e| format!("reading response: {e}"))?;
    let (head, body) = raw
        .split_once("\r\n\r\n")
        .ok_or_else(|| "malformed HTTP response (no header/body split)".to_string())?;
    let status_line = head.lines().next().unwrap_or("");
    let code: u16 = status_line
        .split_whitespace()
        .nth(1)
        .and_then(|c| c.parse().ok())
        .ok_or_else(|| format!("malformed HTTP status line: {status_line}"))?;
    Ok((code, body.trim().to_string()))
}

fn check(base: &Base, label: &str, path: &str, token: Option<&str>) -> bool {
    match get(base, path, token) {
        Ok((code, body)) => {
            println!("{label}: {code} {body}");
            code == 200
        }
        Err(e) => {
            eprintln!("{label}: {e}");
            false
        }
    }
}

fn main() {
    let url = std::env::var("SVP_AGENT_URL")
        .unwrap_or_else(|_| "http://127.0.0.1:8787".to_string());
    let token = std::env::var("SVP_AGENT_TOKEN").unwrap_or_default();

    let base = match parse_base(url.trim_end_matches('/')) {
        Ok(b) => b,
        Err(e) => {
            eprintln!("{e}");
            std::process::exit(1);
        }
    };

    let mut ok = check(&base, "health", "/api/health", None); // public
    ok = check(&base, "status", "/api/status", Some(&token)) && ok;
    if !ok {
        std::process::exit(1);
    }
}
