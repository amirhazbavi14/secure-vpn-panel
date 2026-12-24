// Secure VPN Panel - complete Rust client for the agent API.
// Standard library only: raw TcpStream, no crates. Subcommands: health,
// status, peers, logs, add-peer <pubkey> <allowed-ips> [name],
// remove-peer <pubkey>, sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Plain HTTP only - std has no TLS. Fine for the local agent
// (http://127.0.0.1:8787) or an SSH tunnel; for a remote HTTPS agent use
// a real HTTP crate such as reqwest. Exit: 0 ok, 1 failure, 2 usage.
use std::io::{Read, Write};
use std::net::{TcpStream, ToSocketAddrs};
use std::time::Duration;

const USAGE: &str = "Usage: status <command> [args]\n  health | status | peers | logs\n  add-peer <pubkey> <allowed-ips> [name]\n  remove-peer <pubkey>\n  sub <token> [plain|clash|singbox]\n  --help\nEnv: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN";

struct Base {
    host: String,
    port: u16,
    prefix: String,
}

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
    let (host, port) = if let Some(end) = authority.find(']') {
        let host = &authority[1..end];
        let port = match authority[end + 1..].strip_prefix(':') {
            Some(p) => p.parse().map_err(|_| format!("bad port in {url}"))?,
            None => 80,
        };
        (host.to_string(), port)
    } else if let Some((h, p)) = authority.rsplit_once(':') {
        (h.to_string(), p.parse().map_err(|_| format!("bad port in {url}"))?)
    } else {
        (authority.to_string(), 80)
    };
    Ok(Base { host, port, prefix })
}

fn urlencode(s: &str) -> String {
    let mut out = String::new();
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(b as char)
            }
            _ => out.push_str(&format!("%{b:02X}")),
        }
    }
    out
}

fn json_escape(s: &str) -> String {
    let mut out = String::new();
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out
}

/// Decode a chunked body; returns input unchanged if it does not parse.
fn dechunk(body: &str) -> String {
    let mut out = String::new();
    let mut rest = body;
    loop {
        let Some(eol) = rest.find("\r\n") else { return body.to_string() };
        let Ok(size) = usize::from_str_radix(rest[..eol].trim(), 16) else {
            return body.to_string();
        };
        if size == 0 {
            return out;
        }
        let start = eol + 2;
        if start + size > rest.len() {
            return body.to_string();
        }
        out.push_str(&rest[start..start + size]);
        rest = &rest[start + size..];
        rest = rest.strip_prefix("\r\n").unwrap_or(rest);
    }
}

fn request(
    base: &Base,
    method: &str,
    path: &str,
    token: Option<&str>,
    payload: Option<&str>,
) -> i32 {
    if let Some(t) = token {
        if t.is_empty() {
            eprintln!("error: SVP_AGENT_TOKEN is not set (required for this command)");
            return 2;
        }
    }
    let addr = match (base.host.as_str(), base.port).to_socket_addrs() {
        Ok(mut it) => match it.next() {
            Some(a) => a,
            None => {
                eprintln!("error: cannot resolve {}:{}", base.host, base.port);
                return 1;
            }
        },
        Err(e) => {
            eprintln!("error: cannot resolve {}:{}: {e}", base.host, base.port);
            return 1;
        }
    };
    let mut stream = match TcpStream::connect_timeout(&addr, Duration::from_secs(15)) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("error: agent unreachable at {addr}: {e}");
            return 1;
        }
    };
    let _ = stream.set_read_timeout(Some(Duration::from_secs(15)));
    let mut req = format!(
        "{method} {}{path} HTTP/1.1\r\nHost: {}:{}\r\nAccept: application/json\r\n",
        base.prefix, base.host, base.port
    );
    if let Some(t) = token {
        req.push_str(&format!("Authorization: Bearer {t}\r\n"));
    }
    if let Some(p) = payload {
        req.push_str(&format!(
            "Content-Type: application/json\r\nContent-Length: {}\r\n",
            p.len()
        ));
    }
    req.push_str("Connection: close\r\n\r\n");
    if let Some(p) = payload {
        req.push_str(p);
    }
    if let Err(e) = stream.write_all(req.as_bytes()) {
        eprintln!("error: sending request: {e}");
        return 1;
    }
    let mut raw = String::new();
    if let Err(e) = stream.read_to_string(&mut raw) {
        eprintln!("error: reading response: {e}");
        return 1;
    }
    let Some((head, body)) = raw.split_once("\r\n\r\n") else {
        eprintln!("error: malformed HTTP response");
        return 1;
    };
    let code: u16 = head
        .lines()
        .next()
        .and_then(|l| l.split_whitespace().nth(1))
        .and_then(|c| c.parse().ok())
        .unwrap_or(0);
    let shown = if head.to_ascii_lowercase().contains("transfer-encoding: chunked") {
        dechunk(body)
    } else {
        body.to_string()
    };
    let shown = shown.trim_end_matches('\n');
    if (200..300).contains(&code) {
        if !shown.is_empty() {
            println!("{shown}");
        }
        0
    } else {
        let clean = path.split('?').next().unwrap_or(path);
        eprintln!("error: {method} {clean} -> HTTP {code}");
        if !shown.is_empty() {
            eprintln!("{shown}");
        }
        1
    }
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.is_empty() || matches!(args[0].as_str(), "-h" | "--help" | "help") {
        println!("{USAGE}");
        std::process::exit(if args.is_empty() { 2 } else { 0 });
    }
    let url = std::env::var("SVP_AGENT_URL")
        .unwrap_or_else(|_| "http://127.0.0.1:8787".to_string());
    let token = std::env::var("SVP_AGENT_TOKEN").unwrap_or_default();
    let base = match parse_base(url.trim_end_matches('/')) {
        Ok(b) => b,
        Err(e) => {
            eprintln!("error: {e}");
            std::process::exit(1);
        }
    };
    let cmd = args[0].as_str();
    let rest = &args[1..];
    let code = match (cmd, rest.len()) {
        ("health", 0) => request(&base, "GET", "/api/health", None, None),
        ("status" | "peers" | "logs", 0) => {
            request(&base, "GET", &format!("/api/{cmd}"), Some(&token), None)
        }
        ("add-peer", 2 | 3) => {
            let mut payload = format!(
                "{{\"public_key\":\"{}\",\"allowed_ips\":\"{}\"",
                json_escape(&rest[0]),
                json_escape(&rest[1])
            );
            if rest.len() == 3 {
                payload.push_str(&format!(",\"name\":\"{}\"", json_escape(&rest[2])));
            }
            payload.push('}');
            request(&base, "POST", "/api/peers", Some(&token), Some(&payload))
        }
        ("remove-peer", 1) => request(
            &base,
            "DELETE",
            &format!("/api/peers/{}", urlencode(&rest[0])),
            Some(&token),
            None,
        ),
        ("sub", 1 | 2) => {
            let format = if rest.len() == 2 { rest[1].as_str() } else { "plain" };
            if !matches!(format, "plain" | "clash" | "singbox") {
                eprintln!("error: format must be plain, clash or singbox");
                std::process::exit(2);
            }
            request(
                &base,
                "GET",
                &format!("/sub/{}?format={format}", urlencode(&rest[0])),
                None,
                None,
            )
        }
        _ => {
            eprintln!("{USAGE}");
            2
        }
    };
    std::process::exit(code);
}
