#!/usr/bin/env Rscript
# Secure VPN Panel - complete R client for the agent API.
#
# Honest prerequisites: if the `curl` package is installed
# (install.packages("curl")) it is used for every request, including
# HTTPS, with real status codes. Without it, a base-R raw-socket
# fallback handles plain http:// URLs (the local agent default);
# https:// without the curl package is an explicit error, not a
# silent downgrade.
#
# Subcommands: health, status, peers, logs,
# add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
# sub <token> [plain|clash|singbox], --help.
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Run: Rscript status.R health
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.

usage <- paste0(
  "Usage: Rscript status.R <command> [args]\n",
  "  health | status | peers | logs\n",
  "  add-peer <pubkey> <allowed-ips> [name]\n",
  "  remove-peer <pubkey>\n",
  "  sub <token> [plain|clash|singbox]\n",
  "  --help\n",
  "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN")

base <- sub("/+$", "", Sys.getenv("SVP_AGENT_URL", "http://127.0.0.1:8787"))
if (!nzchar(base)) base <- "http://127.0.0.1:8787"
token <- Sys.getenv("SVP_AGENT_TOKEN")

url_encode <- function(s) {
  bytes <- charToRaw(enc2utf8(s))
  paste(vapply(bytes, function(b) {
    ch <- rawToChar(b)
    if (grepl("^[A-Za-z0-9._~-]$", ch)) ch else sprintf("%%%02X", as.integer(b))
  }, character(1)), collapse = "")
}

json_escape <- function(s) {
  s <- gsub("\\", "\\\\", s, fixed = TRUE)
  s <- gsub('"', '\\"', s, fixed = TRUE)
  s <- gsub("\n", "\\n", s, fixed = TRUE)
  s <- gsub("\r", "\\r", s, fixed = TRUE)
  gsub("\t", "\\t", s, fixed = TRUE)
}

# Returns list(code = <int>, body = <string>) or stops with an error.
fetch_curl <- function(method, path, auth, payload) {
  handle <- curl::new_handle(timeout = 15, customrequest = method)
  headers <- c(Accept = "application/json")
  if (auth) headers <- c(headers, Authorization = paste("Bearer", token))
  if (!is.null(payload)) {
    headers <- c(headers, "Content-Type" = "application/json")
    curl::handle_setopt(handle, postfields = payload)
  }
  curl::handle_setheaders(handle, .list = as.list(headers))
  res <- curl::curl_fetch_memory(paste0(base, path), handle = handle)
  list(code = res$status_code, body = rawToChar(res$content))
}

# Base-R fallback: raw HTTP/1.1 over a socket, http:// only.
# The agent replies with Content-Length; chunked bodies are decoded.
fetch_socket <- function(method, path, auth, payload) {
  m <- regmatches(base, regexec(
    "^http://([^/:]+)(?::([0-9]+))?(/.*)?$", base))[[1]]
  if (length(m) == 0) {
    stop("base-R fallback only supports http://host[:port][/prefix]; ",
         "install the curl package for https://")
  }
  host <- m[2]
  port <- if (nzchar(m[3])) as.integer(m[3]) else 80L
  prefix <- sub("/+$", "", m[4])
  con <- socketConnection(host, port = port, blocking = TRUE,
                          open = "r+b", timeout = 15)
  on.exit(close(con))
  lines <- c(
    paste(method, paste0(prefix, path), "HTTP/1.1"),
    paste0("Host: ", host, ":", port),
    "Accept: application/json",
    if (auth) paste0("Authorization: Bearer ", token),
    if (!is.null(payload)) c("Content-Type: application/json",
                             paste0("Content-Length: ",
                                    nchar(payload, type = "bytes"))),
    "Connection: close", "", payload)
  writeLines(paste(lines, collapse = "\r\n"), con, sep = "")
  flush(con)
  raw <- readChar(con, 1048576L, useBytes = TRUE)
  if (length(raw) == 0 || !nzchar(raw)) stop("empty response from agent")
  split_at <- regexpr("\r\n\r\n", raw, fixed = TRUE)
  head <- substr(raw, 1, split_at - 1)
  body <- substr(raw, split_at + 4, nchar(raw, type = "bytes"))
  code <- as.integer(sub("^HTTP/[^ ]+ ([0-9]+).*", "\\1",
                         strsplit(head, "\r\n")[[1]][1]))
  if (grepl("transfer-encoding:\\s*chunked", head, ignore.case = TRUE)) {
    out <- ""
    rest <- body
    repeat {
      eol <- regexpr("\r\n", rest, fixed = TRUE)
      if (eol < 0) break
      size <- strtoi(substr(rest, 1, eol - 1), base = 16L)
      if (is.na(size) || size <= 0) break
      out <- paste0(out, substr(rest, eol + 2, eol + 1 + size))
      rest <- substr(rest, eol + 4 + size, nchar(rest, type = "bytes"))
    }
    body <- out
  }
  list(code = code, body = body)
}

fetch <- if (requireNamespace("curl", quietly = TRUE)) {
  fetch_curl
} else {
  fetch_socket
}

request <- function(method, path, auth, payload = NULL) {
  if (auth && !nzchar(token)) {
    message("error: SVP_AGENT_TOKEN is not set (required for this command)")
    return(2L)
  }
  res <- tryCatch(fetch(method, path, auth, payload),
                  error = function(e) e)
  if (inherits(res, "error")) {
    message("error: cannot reach agent at ", base, ": ",
            conditionMessage(res))
    return(1L)
  }
  shown <- sub("\n$", "", res$body)
  if (res$code >= 200 && res$code < 300) {
    if (nzchar(shown)) cat(shown, "\n", sep = "")
    0L
  } else {
    message("error: ", method, " ", sub("\\?.*$", "", path),
            " -> HTTP ", res$code)
    if (nzchar(shown)) message(shown)
    1L
  }
}

args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 0 || args[1] %in% c("-h", "--help", "help")) {
  cat(usage, "\n", sep = "")
  quit(status = if (length(args) == 0) 2L else 0L)
}
cmd <- args[1]
rest <- args[-1]
code <- -1L
if (cmd == "health" && length(rest) == 0) {
  code <- request("GET", "/api/health", FALSE)
} else if (cmd %in% c("status", "peers", "logs") && length(rest) == 0) {
  code <- request("GET", paste0("/api/", cmd), TRUE)
} else if (cmd == "add-peer" && length(rest) %in% c(2, 3)) {
  payload <- sprintf('{"public_key":"%s","allowed_ips":"%s"',
                     json_escape(rest[1]), json_escape(rest[2]))
  if (length(rest) == 3) {
    payload <- paste0(payload, sprintf(',"name":"%s"',
                                       json_escape(rest[3])))
  }
  code <- request("POST", "/api/peers", TRUE, paste0(payload, "}"))
} else if (cmd == "remove-peer" && length(rest) == 1) {
  code <- request("DELETE", paste0("/api/peers/", url_encode(rest[1])), TRUE)
} else if (cmd == "sub" && length(rest) %in% c(1, 2)) {
  fmt <- if (length(rest) == 2) rest[2] else "plain"
  if (!fmt %in% c("plain", "clash", "singbox")) {
    message("error: format must be plain, clash or singbox")
    quit(status = 2L)
  }
  code <- request("GET",
                  paste0("/sub/", url_encode(rest[1]), "?format=", fmt),
                  FALSE)
}
if (code < 0) {
  message(usage)
  quit(status = 2L)
}
quit(status = code)
