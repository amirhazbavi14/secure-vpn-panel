/* Secure VPN Panel — C API client example (POSIX sockets, no libraries).
 * Calls GET /api/health (public) and GET /api/status (Bearer token),
 * prints both JSON responses, exits 1 on any failure.
 *
 * Plain HTTP only: SVP_AGENT_URL must be http://host[:port][/prefix].
 * For an HTTPS agent, put a local reverse proxy in front of it or use a
 * TLS library (OpenSSL/libcurl) — raw sockets cannot speak TLS. The agent
 * itself binds to 127.0.0.1 by default, so plain HTTP to localhost (or
 * through an SSH tunnel) is the intended use here.
 *
 * Build & run:
 *   cc -std=c11 -O2 -o status status.c
 *   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> ./status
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

static bool parse_url(const char *url, Target *out) {
    strcpy(out->port, "80");
    out->prefix[0] = '\0';
    if (strncmp(url, "https://", 8) == 0) {
        fprintf(stderr,
                "error: https:// is not supported by this raw-socket example; "
                "use http:// to the agent directly (localhost/SSH tunnel) "
                "or a TLS library\n");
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

/* Case-insensitive substring search (for the chunked header). */
static bool contains_ci(const char *haystack, const char *needle) {
    size_t nlen = strlen(needle);
    for (const char *p = haystack; *p; p++) {
        size_t i = 0;
        while (i < nlen && p[i] &&
               tolower((unsigned char)p[i]) == tolower((unsigned char)needle[i]))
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
        read_pos = start + (size_t)size + 2; /* skip trailing CRLF */
    }
    body[write_pos] = '\0';
    return write_pos;
}

/* One HTTP GET; prints "GET <path> -> <code>" and the body. True on 200. */
static bool get(const Target *t, const char *path, const char *token) {
    struct addrinfo hints = {0}, *res = NULL;
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    if (getaddrinfo(t->host, t->port, &hints, &res) != 0) {
        fprintf(stderr, "error: cannot resolve %s\n", t->host);
        return false;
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
        return false;
    }

    char req[2048];
    int req_len = snprintf(req, sizeof(req),
                           "GET %s%s HTTP/1.1\r\n"
                           "Host: %s%s%s:%s\r\n"
                           "Accept: application/json\r\n"
                           "%s%s%s"
                           "Connection: close\r\n\r\n",
                           t->prefix, path,
                           strchr(t->host, ':') ? "[" : "", t->host,
                           strchr(t->host, ':') ? "]" : "", t->port,
                           token[0] ? "Authorization: Bearer " : "", token,
                           token[0] ? "\r\n" : "");
    size_t sent = 0;
    while (sent < (size_t)req_len) {
        ssize_t n = send(fd, req + sent, (size_t)req_len - sent, 0);
        if (n <= 0) {
            fprintf(stderr, "error: send failed (%s)\n", strerror(errno));
            close(fd);
            return false;
        }
        sent += (size_t)n;
    }

    size_t cap = 16384, len = 0;
    char *raw = malloc(cap);
    if (!raw) { close(fd); return false; }
    ssize_t n;
    while ((n = recv(fd, raw + len, cap - len - 1, 0)) > 0) {
        len += (size_t)n;
        if (cap - len - 1 == 0) {
            cap *= 2;
            char *grown = realloc(raw, cap);
            if (!grown) { free(raw); close(fd); return false; }
            raw = grown;
        }
    }
    close(fd);
    raw[len] = '\0';
    if (len == 0) {
        fprintf(stderr, "error: empty response from agent\n");
        free(raw);
        return false;
    }

    int code = 0;
    sscanf(raw, "HTTP/%*s %d", &code);
    char *split = strstr(raw, "\r\n\r\n");
    char *body = split ? split + 4 : raw + len;
    size_t body_len = (size_t)(raw + len - body);
    if (split) {
        *split = '\0'; /* headers only, for the chunked check */
        if (contains_ci(raw, "transfer-encoding: chunked"))
            body_len = dechunk(body, body_len);
    }

    printf("GET %s -> %d\n%.*s", path, code, (int)body_len, body);
    if (body_len == 0 || body[body_len - 1] != '\n') printf("\n");
    free(raw);
    return code == 200;
}

int main(void) {
    const char *url = getenv("SVP_AGENT_URL");
    if (!url || !*url) url = "http://127.0.0.1:8787";
    const char *token = getenv("SVP_AGENT_TOKEN");
    if (!token) token = "";

    Target target;
    if (!parse_url(url, &target)) return 1;
    if (!token[0])
        fprintf(stderr, "warning: SVP_AGENT_TOKEN is not set; /api/status will fail\n");

    bool health_ok = get(&target, "/api/health", "");
    bool status_ok = get(&target, "/api/status", token);
    return (health_ok && status_ok) ? 0 : 1;
}
