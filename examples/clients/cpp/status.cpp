// Secure VPN Panel - complete C++ client for the agent API (POSIX sockets).
// Subcommands: health, status, peers, logs,
//   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
//   sub <token> [plain|clash|singbox], --help
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Plain HTTP only: raw sockets cannot speak TLS. Use http:// to the
// agent directly (localhost / SSH tunnel) or a TLS library (libcurl).
// Build: g++ -std=c++17 -O2 -Wall -o status status.cpp
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
#include <arpa/inet.h>
#include <netdb.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#include <cerrno>
#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <optional>
#include <string>

namespace {

const char* kUsage =
    "Usage: status <command> [args]\n"
    "  health | status | peers | logs\n"
    "  add-peer <pubkey> <allowed-ips> [name]\n"
    "  remove-peer <pubkey>\n"
    "  sub <token> [plain|clash|singbox]\n"
    "  --help\n"
    "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN\n";

struct Target {
    std::string host;
    std::string port = "80";
    std::string prefix;
};

bool parseUrl(const std::string& url, Target& out, std::string& err) {
    const std::string scheme = "http://";
    if (url.rfind("https://", 0) == 0) {
        err = "https:// is not supported by this raw-socket client; use "
              "http:// to the agent directly (localhost/SSH tunnel) or a "
              "TLS library";
        return false;
    }
    if (url.rfind(scheme, 0) != 0) {
        err = "SVP_AGENT_URL must start with http://";
        return false;
    }
    std::string rest = url.substr(scheme.size());
    std::string authority = rest.substr(0, rest.find('/'));
    if (rest.size() > authority.size()) out.prefix = rest.substr(authority.size());
    while (!out.prefix.empty() && out.prefix.back() == '/') out.prefix.pop_back();
    if (!authority.empty() && authority.front() == '[') {
        size_t close = authority.find(']');
        if (close == std::string::npos) { err = "bad IPv6 host in SVP_AGENT_URL"; return false; }
        out.host = authority.substr(1, close - 1);
        if (close + 1 < authority.size() && authority[close + 1] == ':')
            out.port = authority.substr(close + 2);
    } else {
        size_t colon = authority.rfind(':');
        if (colon != std::string::npos) {
            out.host = authority.substr(0, colon);
            out.port = authority.substr(colon + 1);
        } else {
            out.host = authority;
        }
    }
    if (out.host.empty() || out.port.empty()) {
        err = "bad host:port in SVP_AGENT_URL";
        return false;
    }
    return true;
}

std::string urlencode(const std::string& s) {
    static const char* hex = "0123456789ABCDEF";
    std::string out;
    for (unsigned char c : s) {
        if (std::isalnum(c) || c == '-' || c == '_' || c == '.' || c == '~') {
            out += static_cast<char>(c);
        } else {
            out += '%'; out += hex[c >> 4]; out += hex[c & 15];
        }
    }
    return out;
}

std::string jsonEscape(const std::string& s) {
    std::string out;
    char buf[8];
    for (unsigned char c : s) {
        switch (c) {
            case '"':  out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (c < 0x20) {
                    std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                    out += buf;
                } else {
                    out += static_cast<char>(c);
                }
        }
    }
    return out;
}

std::string toLower(std::string s) {
    for (char& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

std::string dechunk(const std::string& body) {
    std::string out;
    size_t pos = 0;
    while (pos < body.size()) {
        size_t eol = body.find("\r\n", pos);
        if (eol == std::string::npos) return body;
        long size = std::strtol(body.c_str() + pos, nullptr, 16);
        if (size < 0) return body;
        if (size == 0) break;
        size_t start = eol + 2;
        if (start + static_cast<size_t>(size) > body.size()) return body;
        out.append(body, start, static_cast<size_t>(size));
        pos = start + static_cast<size_t>(size) + 2;
    }
    return out;
}

// token: nullopt = public route (no header); empty string = missing token.
int request(const Target& t, const std::string& method, const std::string& path,
            const std::optional<std::string>& token,
            const std::optional<std::string>& payload) {
    if (token && token->empty()) {
        std::cerr << "error: SVP_AGENT_TOKEN is not set "
                     "(required for this command)\n";
        return 2;
    }
    addrinfo hints{};
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    addrinfo* res = nullptr;
    if (getaddrinfo(t.host.c_str(), t.port.c_str(), &hints, &res) != 0) {
        std::cerr << "error: cannot resolve " << t.host << "\n";
        return 1;
    }
    int fd = -1;
    for (addrinfo* ai = res; ai; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd < 0) continue;
        timeval tv{15, 0};
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
        if (connect(fd, ai->ai_addr, ai->ai_addrlen) == 0) break;
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    if (fd < 0) {
        std::cerr << "error: cannot connect to " << t.host << ":" << t.port
                  << " (" << std::strerror(errno) << ")\n";
        return 1;
    }
    std::string hostHeader = t.host.find(':') != std::string::npos
                                 ? "[" + t.host + "]:" + t.port
                                 : t.host + ":" + t.port;
    std::string req = method + " " + t.prefix + path + " HTTP/1.1\r\n"
                      "Host: " + hostHeader + "\r\n"
                      "Accept: application/json\r\n";
    if (token) req += "Authorization: Bearer " + *token + "\r\n";
    if (payload) {
        req += "Content-Type: application/json\r\nContent-Length: " +
               std::to_string(payload->size()) + "\r\n";
    }
    req += "Connection: close\r\n\r\n";
    if (payload) req += *payload;

    size_t sent = 0;
    while (sent < req.size()) {
        ssize_t n = send(fd, req.data() + sent, req.size() - sent, 0);
        if (n <= 0) {
            std::cerr << "error: send failed (" << std::strerror(errno) << ")\n";
            close(fd);
            return 1;
        }
        sent += static_cast<size_t>(n);
    }
    std::string raw;
    char buf[8192];
    ssize_t n;
    while ((n = recv(fd, buf, sizeof(buf), 0)) > 0)
        raw.append(buf, static_cast<size_t>(n));
    close(fd);
    if (raw.empty()) {
        std::cerr << "error: empty response from agent\n";
        return 1;
    }
    int code = 0;
    std::sscanf(raw.c_str(), "HTTP/%*s %d", &code);
    size_t split = raw.find("\r\n\r\n");
    std::string headers = split == std::string::npos ? "" : raw.substr(0, split);
    std::string body = split == std::string::npos ? "" : raw.substr(split + 4);
    if (toLower(headers).find("transfer-encoding: chunked") != std::string::npos)
        body = dechunk(body);
    while (!body.empty() && body.back() == '\n') body.pop_back();
    if (code >= 200 && code < 300) {
        if (!body.empty()) std::cout << body << "\n";
        return 0;
    }
    std::cerr << "error: " << method << " " << path.substr(0, path.find('?'))
              << " -> HTTP " << code << "\n";
    if (!body.empty()) std::cerr << body << "\n";
    return 1;
}

}  // namespace

int main(int argc, char** argv) {
    if (argc < 2 || std::strcmp(argv[1], "-h") == 0 ||
        std::strcmp(argv[1], "--help") == 0 ||
        std::strcmp(argv[1], "help") == 0) {
        std::fputs(kUsage, argc < 2 ? stderr : stdout);
        return argc < 2 ? 2 : 0;
    }
    const char* urlEnv = std::getenv("SVP_AGENT_URL");
    std::string url = (urlEnv && *urlEnv) ? urlEnv : "http://127.0.0.1:8787";
    const char* tokenEnv = std::getenv("SVP_AGENT_TOKEN");
    std::string token = tokenEnv ? tokenEnv : "";
    Target target;
    std::string err;
    if (!parseUrl(url, target, err)) {
        std::cerr << "error: " << err << "\n";
        return 1;
    }
    std::string cmd = argv[1];
    if (cmd == "health" && argc == 2)
        return request(target, "GET", "/api/health", std::nullopt, std::nullopt);
    if ((cmd == "status" || cmd == "peers" || cmd == "logs") && argc == 2)
        return request(target, "GET", "/api/" + cmd, token, std::nullopt);
    if (cmd == "add-peer" && (argc == 4 || argc == 5)) {
        std::string payload = "{\"public_key\":\"" + jsonEscape(argv[2]) +
                              "\",\"allowed_ips\":\"" + jsonEscape(argv[3]) + "\"";
        if (argc == 5) payload += ",\"name\":\"" + jsonEscape(argv[4]) + "\"";
        payload += "}";
        return request(target, "POST", "/api/peers", token, payload);
    }
    if (cmd == "remove-peer" && argc == 3)
        return request(target, "DELETE", "/api/peers/" + urlencode(argv[2]),
                       token, std::nullopt);
    if (cmd == "sub" && (argc == 3 || argc == 4)) {
        std::string fmt = argc == 4 ? argv[3] : "plain";
        if (fmt != "plain" && fmt != "clash" && fmt != "singbox") {
            std::cerr << "error: format must be plain, clash or singbox\n";
            return 2;
        }
        return request(target, "GET",
                       "/sub/" + urlencode(argv[2]) + "?format=" + fmt,
                       std::nullopt, std::nullopt);
    }
    std::fputs(kUsage, stderr);
    return 2;
}
