/* Secure VPN Panel - complete C client for the agent API (POSIX sockets).
 * Subcommands: health, status, peers, logs,
 *   add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
 *   sub <token> [plain|clash|singbox], --help
 * Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
 * (Bearer for /api/ routes except public health; never printed).
 * Plain HTTP only: raw sockets cannot speak TLS. Use http:// to the
 * agent directly (localhost / SSH tunnel) or a TLS library (libcurl).
 * Build: cc -std=c11 -O2 -Wall -o status status.c
 * Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
 */
#define _POSIX_C_SOURCE 200809L
#include <arpa/inet.h>
#include <ctype.h>
#include <errno.h>
#include <netdb.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

typedef struct {
    char host[256];
    char port[16];
    char prefix[256]; /* optional path prefix, no trailing slash */
} Target;

static const char *USAGE =
    "Usage: status <command> [args]\n"
    "  health | status | peers | logs\n"
    "  add-peer <pubkey> <allowed-ips> [name]\n"
    "  remove-peer <pubkey>\n"
    "  sub <token> [plain|clash|singbox]\n"
    "  --help\n"
    "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN\n";

static bool parse_url(const char *url, Target *out) {
    strcpy(out->port, "80");
    out->prefix[0] = '\0';
    if (strncmp(url, "https://", 8) == 0) {
        fprintf(stderr, "error: https:// is not supported by this raw-socket "
                        "client; use http:// to the agent directly "
                        "(localhost/SSH tunnel) or a TLS library\n");
        return false;
    }
    if (strncmp(url, "http://", 7) != 0) {
        fprintf(stderr, "error: SVP_AGENT_URL must start with http://\n");
        return false;
    }
    const char *rest = url + 7;
    const char *slash = strchr(rest, '/');
    size_t auth_len = slash ? (size_t)(slash - rest) : strlen(rest);
    char authority[320];
    if (auth_len >= sizeof(authority)) {
        fprintf(stderr, "error: SVP_AGENT_URL host too long\n");
        return false;
    }
    memcpy(authority, rest, auth_len);
    authority[auth_len] = '\0';
    if (slash) {
        snprintf(out->prefix, sizeof(out->prefix), "%s", slash);
        size_t len = strlen(out->prefix);
        while (len > 0 && out->prefix[len - 1] == '/') out->prefix[--len] = '\0';
    }
    if (authority[0] == '[') { /* [::1]:8787 */
        char *close_bracket = strchr(authority, ']');
        if (!close_bracket) {
            fprintf(stderr, "error: bad IPv6 host in SVP_AGENT_URL\n");
            return false;
        }
        size_t host_len = (size_t)(close_bracket - authority - 1);
        if (host_len >= sizeof(out->host)) return false;
        memcpy(out->host, authority + 1, host_len);
        out->host[host_len] = '\0';
        if (close_bracket[1] == ':')
            snprintf(out->port, sizeof(out->port), "%s", close_bracket + 2);
    } else {
        char *colon = strrchr(authority, ':');
        if (colon) {
            *colon = '\0';
            if (strlen(colon + 1) >= sizeof(out->port)) return false;
            strcpy(out->port, colon + 1);
        }
        if (strlen(authority) >= sizeof(out->host)) return false;
        strcpy(out->host, authority);
    }
    if (out->host[0] == '\0' || out->port[0] == '\0') {
        fprintf(stderr, "error: bad host:port in SVP_AGENT_URL\n");
        return false;
    }
    return true;
}

/* Percent-encode into out (out must hold 3*strlen(s)+1). */
static void urlencode(const char *s, char *out) {
    static const char hex[] = "0123456789ABCDEF";
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (isalnum(c) || c == '-' || c == '_' || c == '.' || c == '~') {
            *out++ = (char)c;
        } else {
            *out++ = '%'; *out++ = hex[c >> 4]; *out++ = hex[c & 15];
        }
    }
    *out = '\0';
}

/* JSON-escape into out (out must hold 6*strlen(s)+1). */
static void json_escape(const char *s, char *out) {
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        switch (c) {
            case '"':  *out++ = '\\'; *out++ = '"';  break;
            case '\\': *out++ = '\\'; *out++ = '\\'; break;
            case '\n': *out++ = '\\'; *out++ = 'n';  break;
            case '\r': *out++ = '\\'; *out++ = 'r';  break;
            case '\t': *out++ = '\\'; *out++ = 't';  break;
            default:
                if (c < 0x20) out += sprintf(out, "\\u%04x", c);
                else *out++ = (char)c;
        }
    }
    *out = '\0';
}

static bool contains_ci(const char *haystack, const char *needle) {
    size_t nlen = strlen(needle);
    for (; *haystack; haystack++) {
        size_t i = 0;
        while (i < nlen && haystack[i] &&
               tolower((unsigned char)haystack[i]) ==
                   tolower((unsigned char)needle[i]))
            i++;
        if (i == nlen) return true;
    }
    return false;
}

/* Decode a chunked body in place; returns the new length. */
static size_t dechunk(char *body, size_t len) {
    size_t read_pos = 0, write_pos = 0;
    while (read_pos < len) {
        char *eol = strstr(body + read_pos, "\r\n");
        if (!eol) break;
        long size = strtol(body + read_pos, NULL, 16);
        if (size <= 0) break;
        size_t start = (size_t)(eol - body) + 2;
        if (start + (size_t)size > len) break;
        memmove(body + write_pos, body + start, (size_t)size);
        write_pos += (size_t)size;
        read_pos = start + (size_t)size + 2;
    }
    body[write_pos] = '\0';
    return write_pos;
}

/* One HTTP request. token==NULL means no auth header (public route).
 * Returns 0 on HTTP 2xx, 1 otherwise. */
static int request(const Target *t, const char *method, const char *path,
                   const char *token, const char *payload) {
    if (token && !token[0]) {
        fprintf(stderr, "error: SVP_AGENT_TOKEN is not set "
                        "(required for this command)\n");
        return 2;
    }
    struct addrinfo hints = {0}, *res = NULL;
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    if (getaddrinfo(t->host, t->port, &hints, &res) != 0) {
        fprintf(stderr, "error: cannot resolve %s\n", t->host);
        return 1;
    }
    int fd = -1;
    for (struct addrinfo *ai = res; ai; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd < 0) continue;
        struct timeval tv = {15, 0};
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
        if (connect(fd, ai->ai_addr, ai->ai_addrlen) == 0) break;
        close(fd);
        fd = -1;
    }
    freeaddrinfo(res);
    if (fd < 0) {
        fprintf(stderr, "error: cannot connect to %s:%s (%s)\n",
                t->host, t->port, strerror(errno));
        return 1;
    }

    size_t req_cap = strlen(path) + strlen(t->prefix) +
                     (token ? strlen(token) : 0) +
                     (payload ? strlen(payload) : 0) + 512;
    char *req = malloc(req_cap);
    if (!req) { close(fd); return 1; }
    int req_len = snprintf(
        req, req_cap,
        "%s %s%s HTTP/1.1\r\n"
        "Host: %s%s%s:%s\r\n"
        "Accept: application/json\r\n"
        "%s%s%s"
        "%s%zu%s"
        "Connection: close\r\n\r\n"
        "%s",
        method, t->prefix, path,
        strchr(t->host, ':') ? "[" : "", t->host,
        strchr(t->host, ':') ? "]" : "", t->port,
        token ? "Authorization: Bearer " : "", token ? token : "",
        token ? "\r\n" : "",
        payload ? "Content-Type: application/json\r\nContent-Length: " : "",
        payload ? strlen(payload) : (size_t)0,
        payload ? "\r\n" : "",
        payload ? payload : "");
    size_t sent = 0;
    while (sent < (size_t)req_len) {
        ssize_t n = send(fd, req + sent, (size_t)req_len - sent, 0);
        if (n <= 0) {
            fprintf(stderr, "error: send failed (%s)\n", strerror(errno));
            free(req); close(fd);
            return 1;
        }
        sent += (size_t)n;
    }
    free(req);

    size_t cap = 16384, len = 0;
    char *raw = malloc(cap);
    if (!raw) { close(fd); return 1; }
    ssize_t n;
    while ((n = recv(fd, raw + len, cap - len - 1, 0)) > 0) {
        len += (size_t)n;
        if (cap - len - 1 == 0) {
            cap *= 2;
            char *grown = realloc(raw, cap);
            if (!grown) { free(raw); close(fd); return 1; }
            raw = grown;
        }
    }
    close(fd);
    raw[len] = '\0';
    if (len == 0) {
        fprintf(stderr, "error: empty response from agent\n");
        free(raw);
        return 1;
    }
    int code = 0;
    sscanf(raw, "HTTP/%*s %d", &code);
    char *split = strstr(raw, "\r\n\r\n");
    char *body = split ? split + 4 : raw + len;
    size_t body_len = (size_t)(raw + len - body);
    if (split) {
        *split = '\0';
        if (contains_ci(raw, "transfer-encoding: chunked"))
            body_len = dechunk(body, body_len);
    }
    while (body_len > 0 && body[body_len - 1] == '\n') body_len--;
    int rc;
    if (code >= 200 && code < 300) {
        if (body_len) printf("%.*s\n", (int)body_len, body);
        rc = 0;
    } else {
        char clean[512];
        snprintf(clean, sizeof(clean), "%s", path);
        char *q = strchr(clean, '?');
        if (q) *q = '\0';
        fprintf(stderr, "error: %s %s -> HTTP %d\n", method, clean, code);
        if (body_len) fprintf(stderr, "%.*s\n", (int)body_len, body);
        rc = 1;
    }
    free(raw);
    return rc;
}

int main(int argc, char **argv) {
    if (argc < 2 || strcmp(argv[1], "-h") == 0 ||
        strcmp(argv[1], "--help") == 0 || strcmp(argv[1], "help") == 0) {
        fputs(USAGE, argc < 2 ? stderr : stdout);
        return argc < 2 ? 2 : 0;
    }
    const char *url = getenv("SVP_AGENT_URL");
    if (!url || !*url) url = "http://127.0.0.1:8787";
    const char *token = getenv("SVP_AGENT_TOKEN");
    if (!token) token = "";
    Target target;
    if (!parse_url(url, &target)) return 1;

    const char *cmd = argv[1];
    if (strcmp(cmd, "health") == 0 && argc == 2)
        return request(&target, "GET", "/api/health", NULL, NULL);
    if ((strcmp(cmd, "status") == 0 || strcmp(cmd, "peers") == 0 ||
         strcmp(cmd, "logs") == 0) && argc == 2) {
        char path[64];
        snprintf(path, sizeof(path), "/api/%s", cmd);
        return request(&target, "GET", path, token, NULL);
    }
    if (strcmp(cmd, "add-peer") == 0 && (argc == 4 || argc == 5)) {
        size_t cap = 6 * (strlen(argv[2]) + strlen(argv[3]) +
                          (argc == 5 ? strlen(argv[4]) : 0)) + 128;
        char *payload = malloc(cap), *e1 = malloc(6 * strlen(argv[2]) + 1);
        char *e2 = malloc(6 * strlen(argv[3]) + 1);
        char *e3 = argc == 5 ? malloc(6 * strlen(argv[4]) + 1) : NULL;
        if (!payload || !e1 || !e2 || (argc == 5 && !e3)) return 1;
        json_escape(argv[2], e1);
        json_escape(argv[3], e2);
        if (argc == 5) {
            json_escape(argv[4], e3);
            snprintf(payload, cap,
                     "{\"public_key\":\"%s\",\"allowed_ips\":\"%s\","
                     "\"name\":\"%s\"}", e1, e2, e3);
        } else {
            snprintf(payload, cap,
                     "{\"public_key\":\"%s\",\"allowed_ips\":\"%s\"}", e1, e2);
        }
        int rc = request(&target, "POST", "/api/peers", token, payload);
        free(payload); free(e1); free(e2); free(e3);
        return rc;
    }
    if (strcmp(cmd, "remove-peer") == 0 && argc == 3) {
        char *enc = malloc(3 * strlen(argv[2]) + 1);
        if (!enc) return 1;
        urlencode(argv[2], enc);
        char *path = malloc(strlen(enc) + 32);
        if (!path) { free(enc); return 1; }
        sprintf(path, "/api/peers/%s", enc);
        int rc = request(&target, "DELETE", path, token, NULL);
        free(enc); free(path);
        return rc;
    }
    if (strcmp(cmd, "sub") == 0 && (argc == 3 || argc == 4)) {
        const char *fmt = argc == 4 ? argv[3] : "plain";
        if (strcmp(fmt, "plain") && strcmp(fmt, "clash") &&
            strcmp(fmt, "singbox")) {
            fprintf(stderr, "error: format must be plain, clash or singbox\n");
            return 2;
        }
        char *enc = malloc(3 * strlen(argv[2]) + 1);
        if (!enc) return 1;
        urlencode(argv[2], enc);
        char *path = malloc(strlen(enc) + 64);
        if (!path) { free(enc); return 1; }
        sprintf(path, "/sub/%s?format=%s", enc, fmt);
        int rc = request(&target, "GET", path, NULL, NULL);
        free(enc); free(path);
        return rc;
    }
    fputs(USAGE, stderr);
    return 2;
}
