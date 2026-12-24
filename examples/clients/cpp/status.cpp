// Secure VPN Panel — C++ API client example (POSIX sockets, no libraries).
// Calls GET /api/health (public) and GET /api/status (Bearer token),
// prints both JSON responses, exits 1 on any failure.
//
// Plain HTTP only: SVP_AGENT_URL must be http://host[:port][/prefix].
// For an HTTPS agent, put a local reverse proxy in front of it or use a
// TLS library (OpenSSL/libcurl) — raw sockets cannot speak TLS. The agent
// itself binds to 127.0.0.1 by default, so plain HTTP to localhost (or
// through an SSH tunnel) is the intended use here.
//
// Build & run:
//   g++ -std=c++17 -O2 -o status status.cpp
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> ./status
#include <arpa/inet.h>
#include <netdb.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

#include <cerrno>
#include <cctype>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <string>

namespace {

struct Target {
    std::string host;    // hostname or IP, without brackets
    std::string port = "80";
    std::string prefix;  // optional path prefix, no trailing slash
};

bool parseUrl(const std::string& url, Target& out, std::string& err) {
    const std::string scheme = "http://";
    if (url.rfind("https://", 0) == 0) {
        err = "https:// is not supported by this raw-socket example; "
              "use http:// to the agent directly (localhost/SSH tunnel) "
              "or a TLS library";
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

    if (!authority.empty() && authority.front() == '[') {  // [::1]:8787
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
    if (out.host.empty() || out.port.empty()) { err = "bad host:port in SVP_AGENT_URL"; return false; }
    return true;
}

std::string toLower(std::string s) {
    for (char& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    return s;
}

// Decode a "Transfer-Encoding: chunked" body; returns input unchanged on error.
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
        pos = start + static_cast<size_t>(size) + 2;  // skip trailing CRLF
    }
    return out;
}

// One HTTP GET; prints "GET <path> -> <code>" and the body. True on 200.
bool get(const Target& t, const std::string& path, const std::string& token) {
    addrinfo hints{};
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    addrinfo* res = nullptr;
    if (getaddrinfo(t.host.c_str(), t.port.c_str(), &hints, &res) != 0) {
        std::cerr << "error: cannot resolve " << t.host << "\n";
        return false;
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
        return false;
    }

    std::string hostHeader = t.host.find(':') != std::string::npos
                                 ? "[" + t.host + "]:" + t.port
                                 : t.host + ":" + t.port;
    std::string req = "GET " + t.prefix + path + " HTTP/1.1\r\n"
                      "Host: " + hostHeader + "\r\n"
                      "Accept: application/json\r\n";
    if (!token.empty()) req += "Authorization: Bearer " + token + "\r\n";
    req += "Connection: close\r\n\r\n";

    size_t sent = 0;
    while (sent < req.size()) {
        ssize_t n = send(fd, req.data() + sent, req.size() - sent, 0);
        if (n <= 0) {
            std::cerr << "error: send failed (" << std::strerror(errno) << ")\n";
            close(fd);
            return false;
        }
        sent += static_cast<size_t>(n);
    }

    std::string raw;
    char buf[8192];
    ssize_t n;
    while ((n = recv(fd, buf, sizeof(buf), 0)) > 0) raw.append(buf, static_cast<size_t>(n));
    close(fd);
    if (raw.empty()) {
        std::cerr << "error: empty response from agent\n";
        return false;
    }

    int code = 0;
    std::sscanf(raw.c_str(), "HTTP/%*s %d", &code);
    size_t split = raw.find("\r\n\r\n");
    std::string headers = split == std::string::npos ? "" : raw.substr(0, split);
    std::string body = split == std::string::npos ? "" : raw.substr(split + 4);
    if (toLower(headers).find("transfer-encoding: chunked") != std::string::npos)
        body = dechunk(body);

    std::cout << "GET " << path << " -> " << code << "\n" << body;
    if (body.empty() || body.back() != '\n') std::cout << "\n";
    return code == 200;
}

}  // namespace

int main() {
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
    if (token.empty())
        std::cerr << "warning: SVP_AGENT_TOKEN is not set; /api/status will fail\n";

    bool healthOk = get(target, "/api/health", "");
    bool statusOk = get(target, "/api/status", token);
    return (healthOk && statusOk) ? 0 : 1;
}
