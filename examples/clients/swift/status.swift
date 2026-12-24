// Secure VPN Panel - complete Swift client for the agent API.
// Foundation only (URLSession), no packages. macOS and Linux
// (FoundationNetworking is imported where it exists).
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: swift status.swift health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

let usage = """
Usage: swift status.swift <command> [args]
  health | status | peers | logs
  add-peer <pubkey> <allowed-ips> [name]
  remove-peer <pubkey>
  sub <token> [plain|clash|singbox]
  --help
Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
"""

let env = ProcessInfo.processInfo.environment
var base = env["SVP_AGENT_URL"] ?? "http://127.0.0.1:8787"
if base.isEmpty { base = "http://127.0.0.1:8787" }
while base.hasSuffix("/") { base.removeLast() }
let token = env["SVP_AGENT_TOKEN"] ?? ""

func eprint(_ message: String) {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
}

func urlEncode(_ s: String) -> String {
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-_.~")
    return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
}

/// One synchronous request via URLSession + semaphore.
func request(_ method: String, _ path: String, auth: Bool,
             payload: [String: String]? = nil) -> Int32 {
    if auth && token.isEmpty {
        eprint("error: SVP_AGENT_TOKEN is not set (required for this command)")
        return 2
    }
    guard let url = URL(string: base + path) else {
        eprint("error: invalid URL \(base + path)")
        return 1
    }
    var req = URLRequest(url: url, timeoutInterval: 15)
    req.httpMethod = method
    req.setValue("application/json", forHTTPHeaderField: "Accept")
    if auth {
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
    if let payload = payload {
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)
    }
    var result: Int32 = 1
    let semaphore = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: req) { data, response, error in
        defer { semaphore.signal() }
        if let error = error {
            eprint("error: cannot reach agent at \(base): \(error.localizedDescription)")
            return
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        var shown = ""
        if let data = data {
            if let object = try? JSONSerialization.jsonObject(with: data),
               let pretty = try? JSONSerialization.data(
                   withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
               let prettyText = String(data: pretty, encoding: .utf8) {
                shown = prettyText
            } else if let text = String(data: data, encoding: .utf8) {
                shown = text.hasSuffix("\n") ? String(text.dropLast()) : text
            }
        }
        if (200..<300).contains(code) {
            if !shown.isEmpty { print(shown) }
            result = 0
        } else {
            let clean = path.split(separator: "?").first.map(String.init) ?? path
            eprint("error: \(method) \(clean) -> HTTP \(code)")
            if !shown.isEmpty { eprint(shown) }
            result = 1
        }
    }.resume()
    semaphore.wait()
    return result
}

let args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || ["-h", "--help", "help"].contains(args[0]) {
    print(usage)
    exit(args.isEmpty ? 2 : 0)
}
let cmd = args[0]
let rest = Array(args.dropFirst())
var code: Int32 = -1
switch cmd {
case "health" where rest.isEmpty:
    code = request("GET", "/api/health", auth: false)
case "status", "peers", "logs" where rest.isEmpty:
    code = request("GET", "/api/\(cmd)", auth: true)
case "add-peer" where rest.count == 2 || rest.count == 3:
    var payload = ["public_key": rest[0], "allowed_ips": rest[1]]
    if rest.count == 3 { payload["name"] = rest[2] }
    code = request("POST", "/api/peers", auth: true, payload: payload)
case "remove-peer" where rest.count == 1:
    code = request("DELETE", "/api/peers/\(urlEncode(rest[0]))", auth: true)
case "sub" where rest.count == 1 || rest.count == 2:
    let fmt = rest.count == 2 ? rest[1] : "plain"
    if !["plain", "clash", "singbox"].contains(fmt) {
        eprint("error: format must be plain, clash or singbox")
        exit(2)
    }
    code = request("GET", "/sub/\(urlEncode(rest[0]))?format=\(fmt)", auth: false)
default:
    break
}
if code < 0 {
    eprint(usage)
    exit(2)
}
exit(code)
