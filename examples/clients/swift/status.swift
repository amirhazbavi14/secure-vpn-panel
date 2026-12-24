// Secure VPN Panel — Swift API client example.
// Calls GET /api/health (public) and GET /api/status (Bearer token),
// prints both JSON responses, exits 1 on any failure. Stdlib only:
// Foundation URLSession, no packages. Works on macOS and Linux
// (FoundationNetworking is imported where it exists).
//
// Usage:
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> swift status.swift
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

let env = ProcessInfo.processInfo.environment
var base = env["SVP_AGENT_URL"] ?? "http://127.0.0.1:8787"
while base.hasSuffix("/") { base.removeLast() }
let token = env["SVP_AGENT_TOKEN"] ?? ""

/// Synchronous GET via URLSession + semaphore; prints status and body.
/// Returns true on HTTP 200, false on any other status or network error.
func get(_ path: String, withToken: Bool) -> Bool {
    guard let url = URL(string: base + path) else {
        FileHandle.standardError.write("error: invalid URL \(base + path)\n".data(using: .utf8)!)
        return false
    }
    var request = URLRequest(url: url, timeoutInterval: 15)
    request.setValue("application/json", forHTTPHeaderField: "Accept")
    if withToken {
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }

    var ok = false
    let semaphore = DispatchSemaphore(value: 0)
    URLSession.shared.dataTask(with: request) { data, response, error in
        defer { semaphore.signal() }
        if let error = error {
            FileHandle.standardError.write(
                "error: cannot reach agent at \(base): \(error.localizedDescription)\n"
                    .data(using: .utf8)!)
            return
        }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        print("GET \(path) -> \(code)")
        if let data = data, let text = String(data: data, encoding: .utf8) {
            // Pretty-print when the body is JSON, else print it raw.
            if let object = try? JSONSerialization.jsonObject(with: data),
               let pretty = try? JSONSerialization.data(
                   withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
               let prettyText = String(data: pretty, encoding: .utf8) {
                print(prettyText)
            } else {
                print(text)
            }
        }
        ok = (code == 200)
    }.resume()
    semaphore.wait()
    return ok
}

if token.isEmpty {
    FileHandle.standardError.write(
        "warning: SVP_AGENT_TOKEN is not set; /api/status will fail\n".data(using: .utf8)!)
}
let healthOk = get("/api/health", withToken: false)
let statusOk = get("/api/status", withToken: true)
exit((healthOk && statusOk) ? 0 : 1)
