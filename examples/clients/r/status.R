#!/usr/bin/env Rscript
# Secure VPN Panel — R API client example (health + status check).
#
# Honest prerequisites: base R can open a URL connection and send headers
# (url(..., headers = ...), R >= 4.0), and that is what this script uses —
# no packages needed for plain HTTP to the local agent. Base R's limits:
# it does not expose the HTTP status code, and a non-2xx response surfaces
# as a connection error, so success here means "request succeeded and a
# body came back". For real status codes and reliable HTTPS, install the
# curl package (install.packages("curl")); if it is present this script
# uses it automatically and reports the actual status code.
#
# Usage:
#   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=... Rscript status.R
#
# SVP_AGENT_URL defaults to http://127.0.0.1:8787.
# Exit code: 0 if both calls succeed (HTTP 200 with the curl package),
# 1 otherwise.

check_curl <- function(label, url, token) {
  handle <- curl::new_handle(timeout = 15)
  if (!is.null(token) && nzchar(token)) {
    curl::handle_setheaders(handle, Authorization = paste("Bearer", token))
  }
  res <- tryCatch(curl::curl_fetch_memory(url, handle = handle),
                  error = function(e) e)
  if (inherits(res, "error")) {
    message(label, ": ", conditionMessage(res))
    return(FALSE)
  }
  cat(label, ": ", res$status_code, " ",
      trimws(rawToChar(res$content)), "\n", sep = "")
  res$status_code == 200
}

check_base <- function(label, url, token) {
  headers <- if (!is.null(token) && nzchar(token)) {
    c(Authorization = paste("Bearer", token))
  }
  con <- tryCatch(url(url, open = "rb", headers = headers),
                  error = function(e) e)
  if (inherits(con, "error")) {
    message(label, ": ", conditionMessage(con))
    return(FALSE)
  }
  on.exit(close(con))
  body <- tryCatch(paste(readLines(con, warn = FALSE), collapse = "\n"),
                   error = function(e) e)
  if (inherits(body, "error")) {
    message(label, ": ", conditionMessage(body))
    return(FALSE)
  }
  # No status code available from base R; a body means the request worked.
  cat(label, ": OK ", trimws(body), "\n", sep = "")
  TRUE
}

check <- if (requireNamespace("curl", quietly = TRUE)) check_curl else check_base

base <- sub("/+$", "", Sys.getenv("SVP_AGENT_URL", "http://127.0.0.1:8787"))
token <- Sys.getenv("SVP_AGENT_TOKEN")

ok <- check("health", paste0(base, "/api/health"), NULL) # public, no token
ok <- check("status", paste0(base, "/api/status"), token) && ok
quit(status = if (ok) 0 else 1)
