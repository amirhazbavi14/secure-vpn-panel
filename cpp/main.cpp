// svp-tool — C++17 native helper for secure-vpn-panel v2.3.0
// Honest scope: offline config/key/CIDR/log helper. No network code,
// no VPN server, no tunneling. It only generates/validates files locally.
#include <algorithm>
#include <cctype>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <map>
#include <set>
#include <sstream>
#include <string>
#include <vector>

namespace {
const char* kVersion = "2.3.0";

std::string trim(const std::string& s) {
    size_t a = 0, b = s.size();
    while (a < b && std::isspace(static_cast<unsigned char>(s[a]))) ++a;
    while (b > a && std::isspace(static_cast<unsigned char>(s[b - 1]))) --b;
    return s.substr(a, b - a);
}
std::string lower(std::string s) {
    std::transform(s.begin(), s.end(), s.begin(),
                   [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    return s;
}
std::vector<std::string> split(const std::string& s, char delim) {
    std::vector<std::string> out;
    std::stringstream ss(s);
    std::string part;
    while (std::getline(ss, part, delim)) out.push_back(trim(part));
    return out;
}
bool parseUint(const std::string& s, long& v) {
    if (s.empty()) return false;
    for (char c : s) if (!std::isdigit(static_cast<unsigned char>(c))) return false;
    try { v = std::stol(s); } catch (...) { return false; }
    return true;
}

// WireGuard key: 32 bytes -> 44-char base64 ending with '=' padding.
bool isValidWgKey(const std::string& k) {
    if (k.size() != 44 || k.back() != '=') return false;
    for (size_t i = 0; i + 1 < k.size(); ++i) {
        char c = k[i];
        bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
                  (c >= '0' && c <= '9') || c == '+' || c == '/';
        if (!ok) return false;
    }
    return true;
}

bool parseIPv4(const std::string& s, uint32_t& ip) {
    auto parts = split(s, '.');
    if (parts.size() != 4) return false;
    ip = 0;
    for (const auto& p : parts) {
        long v;
        if (!parseUint(p, v) || v > 255) return false;
        if (p.size() > 1 && p[0] == '0') return false;  // reject leading zeros
        ip = (ip << 8) | static_cast<uint32_t>(v);
    }
    return true;
}
std::string ipv4ToString(uint32_t ip) {
    std::ostringstream o;
    o << ((ip >> 24) & 255) << '.' << ((ip >> 16) & 255) << '.'
      << ((ip >> 8) & 255) << '.' << (ip & 255);
    return o.str();
}
bool parseCidr(const std::string& s, uint32_t& ip, int& prefix) {
    auto pos = s.find('/');
    if (pos == std::string::npos) return false;
    long p;
    if (!parseIPv4(s.substr(0, pos), ip)) return false;
    if (!parseUint(s.substr(pos + 1), p) || p > 32) return false;
    prefix = static_cast<int>(p);
    return true;
}
uint32_t netmaskFor(int prefix) {
    return prefix == 0 ? 0u : (0xFFFFFFFFu << (32 - prefix));
}
bool validEndpoint(const std::string& ep, std::string& why) {
    auto pos = ep.rfind(':');
    if (pos == std::string::npos || pos == 0 || pos + 1 >= ep.size()) {
        why = "expected host:port"; return false;
    }
    std::string host = ep.substr(0, pos);
    long port;
    if (!parseUint(ep.substr(pos + 1), port) || port < 1 || port > 65535) {
        why = "port must be 1-65535"; return false;
    }
    for (char c : host) {
        bool ok = std::isalnum(static_cast<unsigned char>(c)) || c == '.' ||
                  c == '-' || c == '_' || c == '[' || c == ']' || c == ':';
        if (!ok) { why = "invalid character in host"; return false; }
    }
    return true;
}
bool validAllowedIps(const std::string& s) {
    for (const auto& item : split(s, ',')) {
        if (item.empty()) return false;
        uint32_t ip; int prefix;
        if (item.find('/') != std::string::npos) {
            if (!parseCidr(item, ip, prefix)) return false;
        } else if (!parseIPv4(item, ip)) return false;
    }
    return true;
}

int err(const std::string& msg) {
    std::cerr << "error: " << msg << "\n";
    return 1;
}

void printHelp() {
    std::cout <<
        "svp-tool " << kVersion << " — secure-vpn-panel native helper (offline, no network)\n\n"
        "Usage: svp-tool <command> [options]\n\n"
        "Commands:\n"
        "  gen-config      Generate a WireGuard client .conf file\n"
        "                    --name NAME --address IP/PREFIX --private-key KEY\n"
        "                    --server-key KEY --endpoint HOST:PORT\n"
        "                    [--dns IP[,IP]] [--allowed-ips CIDR[,CIDR]]\n"
        "                    [--keepalive SECONDS] [--mtu N] [--out FILE]\n"
        "  validate-key K  Check 44-char base64 WireGuard key format (exit 0/1)\n"
        "  cidr IP/PREFIX  IP/CIDR calculator\n"
        "  next-ip NET/PREFIX [USED-IP ...]   Suggest next free IP\n"
        "  check-config F  Validate a WireGuard .conf file\n"
        "  log-view F [--level error|warn|info] [--tail N]   View/filter a log file\n"
        "  version         Print version\n"
        "  help            This help\n\n"
        "Exit codes: 0 = ok, 1 = invalid input / validation failed, 2 = usage error.\n";
}

int cmdGenConfig(const std::vector<std::string>& args) {
    std::map<std::string, std::string> o;
    o["dns"] = "1.1.1.1"; o["allowed-ips"] = "0.0.0.0/0";
    o["keepalive"] = "25"; o["name"] = "client";
    for (size_t i = 0; i < args.size(); ++i) {
        if (args[i].rfind("--", 0) != 0 || i + 1 >= args.size())
            return err("expected --flag value pairs, got: " + args[i]), 2;
        std::string flag = args[i].substr(2);
        o[flag] = args[++i];
    }
    for (const char* req : {"address", "private-key", "server-key", "endpoint"})
        if (!o.count(req)) { std::cerr << "error: missing --" << req << "\n"; return 2; }
    uint32_t ip; int prefix;
    if (!parseCidr(o["address"], ip, prefix))
        return err("invalid --address (want IP/PREFIX, e.g. 10.8.0.2/32)");
    if (!isValidWgKey(o["private-key"]))
        return err("invalid --private-key (want 44-char base64 WireGuard key)");
    if (!isValidWgKey(o["server-key"]))
        return err("invalid --server-key (want 44-char base64 WireGuard key)");
    std::string why;
    if (!validEndpoint(o["endpoint"], why))
        return err("invalid --endpoint: " + why);
    if (!validAllowedIps(o["allowed-ips"]))
        return err("invalid --allowed-ips (want CIDR list, e.g. 0.0.0.0/0)");
    for (const auto& d : split(o["dns"], ',')) {
        uint32_t dip;
        if (!parseIPv4(d, dip)) return err("invalid --dns entry: " + d);
    }
    long keepalive, mtu = 0;
    if (!parseUint(o["keepalive"], keepalive) || keepalive > 65535)
        return err("invalid --keepalive (0-65535 seconds)");
    if (o.count("mtu") && (!parseUint(o["mtu"], mtu) || mtu < 576 || mtu > 9000))
        return err("invalid --mtu (576-9000)");

    std::ostringstream c;
    c << "# " << o["name"] << " — generated by svp-tool " << kVersion
      << " (secure-vpn-panel)\n"
      << "[Interface]\n"
      << "PrivateKey = " << o["private-key"] << "\n"
      << "Address = " << o["address"] << "\n"
      << "DNS = " << o["dns"] << "\n";
    if (mtu) c << "MTU = " << mtu << "\n";
    c << "\n[Peer]\n"
      << "PublicKey = " << o["server-key"] << "\n"
      << "Endpoint = " << o["endpoint"] << "\n"
      << "AllowedIPs = " << o["allowed-ips"] << "\n";
    if (keepalive) c << "PersistentKeepalive = " << keepalive << "\n";

    if (o.count("out")) {
        std::ofstream f(o["out"]);
        if (!f) return err("cannot write file: " + o["out"]);
        f << c.str();
        std::cout << "wrote " << o["out"] << " (" << c.str().size() << " bytes)\n";
    } else {
        std::cout << c.str();
    }
    return 0;
}

int cmdValidateKey(const std::vector<std::string>& args) {
    if (args.size() != 1) { std::cerr << "usage: svp-tool validate-key <key>\n"; return 2; }
    if (isValidWgKey(args[0])) { std::cout << "valid WireGuard key format\n"; return 0; }
    std::cout << "invalid: expected 44-char base64 ending with '='\n";
    return 1;
}

int cmdCidr(const std::vector<std::string>& args) {
    if (args.size() != 1) { std::cerr << "usage: svp-tool cidr <ip/prefix>\n"; return 2; }
    uint32_t ip; int prefix;
    if (!parseCidr(args[0], ip, prefix)) return err("invalid CIDR: " + args[0]);
    uint32_t mask = netmaskFor(prefix);
    uint32_t network = ip & mask;
    uint32_t broadcast = network | ~mask;
    uint64_t total = (prefix == 32) ? 1 : (1ull << (32 - prefix));
    uint64_t hosts = prefix >= 31 ? total : total - 2;
    uint32_t first = prefix >= 31 ? network : network + 1;
    uint32_t last = prefix >= 31 ? broadcast : broadcast - 1;
    std::cout << "Address:    " << ipv4ToString(ip) << "/" << prefix << "\n"
              << "Network:    " << ipv4ToString(network) << "/" << prefix << "\n"
              << "Broadcast:  " << ipv4ToString(broadcast) << "\n"
              << "Netmask:    " << ipv4ToString(mask) << "\n"
              << "First host: " << ipv4ToString(first) << "\n"
              << "Last host:  " << ipv4ToString(last) << "\n"
              << "Hosts:      " << hosts << " usable (" << total << " total)\n";
    if (prefix == 32) std::cout << "Note: /32 is a single host route.\n";
    if (prefix == 0) std::cout << "Note: /0 matches all IPv4 addresses.\n";
    return 0;
}

int cmdNextIp(const std::vector<std::string>& args) {
    if (args.empty()) {
        std::cerr << "usage: svp-tool next-ip <network/prefix> [used-ip ...]\n"; return 2;
    }
    uint32_t ip; int prefix;
    if (!parseCidr(args[0], ip, prefix)) return err("invalid network: " + args[0]);
    if (prefix >= 31) return err("network too small for host allocation (/" +
                                 std::to_string(prefix) + ")");
    uint32_t network = ip & netmaskFor(prefix);
    uint32_t broadcast = network | ~netmaskFor(prefix);
    std::set<uint32_t> used;
    for (size_t i = 1; i < args.size(); ++i) {
        uint32_t u;
        if (!parseIPv4(args[i], u)) return err("invalid used IP: " + args[i]);
        used.insert(u);
    }
    for (uint64_t cand = static_cast<uint64_t>(network) + 1; cand < broadcast; ++cand) {
        if (!used.count(static_cast<uint32_t>(cand))) {
            std::cout << ipv4ToString(static_cast<uint32_t>(cand)) << "\n";
            return 0;
        }
    }
    return err("no free IP in " + args[0]);
}

int cmdCheckConfig(const std::vector<std::string>& args) {
    if (args.size() != 1) { std::cerr << "usage: svp-tool check-config <file>\n"; return 2; }
    std::ifstream f(args[0]);
    if (!f) return err("cannot open file: " + args[0]);
    std::map<std::string, std::map<std::string, std::string>> sec;
    std::string section, line;
    int lineNo = 0;
    std::vector<std::string> problems, warnings;
    while (std::getline(f, line)) {
        ++lineNo;
        std::string t = trim(line);
        if (t.empty() || t[0] == '#') continue;
        if (t.front() == '[' && t.back() == ']') { section = lower(trim(t.substr(1, t.size() - 2))); continue; }
        auto eq = t.find('=');
        if (eq == std::string::npos) {
            problems.push_back("line " + std::to_string(lineNo) + ": not key = value");
            continue;
        }
        if (section.empty())
            problems.push_back("line " + std::to_string(lineNo) + ": key outside any section");
        sec[section][lower(trim(t.substr(0, eq)))] = trim(t.substr(eq + 1));
    }
    auto get = [&](const char* s, const char* k) -> std::string {
        auto si = sec.find(s);
        if (si == sec.end()) return "";
        auto ki = si->second.find(k);
        return ki == si->second.end() ? "" : ki->second;
    };
    if (!sec.count("interface")) problems.push_back("missing [Interface] section");
    if (!sec.count("peer")) problems.push_back("missing [Peer] section");
    std::string pk = get("interface", "privatekey");
    if (pk.empty()) problems.push_back("[Interface] PrivateKey missing");
    else if (!isValidWgKey(pk)) problems.push_back("[Interface] PrivateKey invalid format");
    std::string addr = get("interface", "address");
    if (addr.empty()) problems.push_back("[Interface] Address missing");
    else {
        uint32_t ip; int prefix;
        bool ok = addr.find('/') != std::string::npos
                      ? parseCidr(split(addr, ',')[0], ip, prefix)
                      : parseIPv4(split(addr, ',')[0], ip);
        if (!ok) problems.push_back("[Interface] Address invalid: " + addr);
    }
    if (get("interface", "dns").empty())
        warnings.push_back("[Interface] DNS missing (system DNS will be used; may leak)");
    std::string pub = get("peer", "publickey");
    if (pub.empty()) problems.push_back("[Peer] PublicKey missing");
    else if (!isValidWgKey(pub)) problems.push_back("[Peer] PublicKey invalid format");
    std::string ep = get("peer", "endpoint");
    if (ep.empty()) problems.push_back("[Peer] Endpoint missing");
    else { std::string why; if (!validEndpoint(ep, why))
        problems.push_back("[Peer] Endpoint invalid: " + why); }
    std::string allowed = get("peer", "allowedips");
    if (allowed.empty()) problems.push_back("[Peer] AllowedIPs missing");
    else if (!validAllowedIps(allowed))
        problems.push_back("[Peer] AllowedIPs invalid: " + allowed);
    if (get("peer", "persistentkeepalive").empty())
        warnings.push_back("[Peer] PersistentKeepalive not set (NAT mappings may expire)");

    for (const auto& p : problems) std::cout << "ERROR:   " << p << "\n";
    for (const auto& w : warnings) std::cout << "WARNING: " << w << "\n";
    if (problems.empty()) {
        std::cout << "OK: " << args[0] << " looks valid"
                  << (warnings.empty() ? "" : " (with warnings)") << "\n";
        return 0;
    }
    std::cout << "FAILED: " << problems.size() << " error(s), "
              << warnings.size() << " warning(s)\n";
    return 1;
}

int cmdLogView(const std::vector<std::string>& args) {
    if (args.empty()) {
        std::cerr << "usage: svp-tool log-view <file> [--level error|warn|info] [--tail N]\n";
        return 2;
    }
    std::string level;
    long tail = -1;
    for (size_t i = 1; i < args.size(); ++i) {
        if (args[i] == "--level" && i + 1 < args.size()) level = lower(args[++i]);
        else if (args[i] == "--tail" && i + 1 < args.size()) {
            if (!parseUint(args[++i], tail)) return err("invalid --tail value");
        } else { std::cerr << "error: unknown option " << args[i] << "\n"; return 2; }
    }
    if (!level.empty() && level != "error" && level != "warn" && level != "info") {
        std::cerr << "error: --level must be error|warn|info\n"; return 2;
    }
    std::ifstream f(args[0]);
    if (!f) return err("cannot open file: " + args[0]);
    std::vector<std::string> lines;
    std::string line;
    long nError = 0, nWarn = 0, nInfo = 0, nOther = 0;
    auto classify = [](const std::string& l) -> std::string {
        std::string s = lower(l);
        if (s.find("error") != std::string::npos || s.find("[err") != std::string::npos) return "error";
        if (s.find("warn") != std::string::npos) return "warn";
        if (s.find("info") != std::string::npos) return "info";
        return "other";
    };
    while (std::getline(f, line)) {
        std::string c = classify(line);
        if (c == "error") ++nError; else if (c == "warn") ++nWarn;
        else if (c == "info") ++nInfo; else ++nOther;
        if (level.empty() || c == level) lines.push_back(line);
    }
    size_t start = 0;
    if (tail >= 0 && static_cast<size_t>(tail) < lines.size())
        start = lines.size() - static_cast<size_t>(tail);
    for (size_t i = start; i < lines.size(); ++i) std::cout << lines[i] << "\n";
    std::cout << "---\ncounts: error=" << nError << " warn=" << nWarn
              << " info=" << nInfo << " other=" << nOther
              << " shown=" << (lines.size() - start) << "\n";
    return 0;
}
}  // namespace

int main(int argc, char* argv[]) {
    if (argc < 2) { printHelp(); return 2; }
    std::string cmd = argv[1];
    std::vector<std::string> args(argv + 2, argv + argc);
    if (cmd == "gen-config") return cmdGenConfig(args);
    if (cmd == "validate-key") return cmdValidateKey(args);
    if (cmd == "cidr") return cmdCidr(args);
    if (cmd == "next-ip") return cmdNextIp(args);
    if (cmd == "check-config") return cmdCheckConfig(args);
    if (cmd == "log-view") return cmdLogView(args);
    if (cmd == "version" || cmd == "--version") {
        std::cout << "svp-tool " << kVersion << " (secure-vpn-panel)\n"; return 0;
    }
    if (cmd == "help" || cmd == "--help" || cmd == "-h") { printHelp(); return 0; }
    std::cerr << "error: unknown command: " << cmd << "\n";
    printHelp();
    return 2;
}
