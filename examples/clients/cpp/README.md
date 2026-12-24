# C++ API client example

`status.cpp` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. No libraries at all — it speaks
plain HTTP over a POSIX socket, parsing `host:port` (and an optional path
prefix) out of `SVP_AGENT_URL`.

**Plain HTTP only.** Raw sockets cannot speak TLS, so an `https://` URL is
rejected with an error. Point it at the agent directly
(`http://127.0.0.1:8787`, the agent's default bind, or through an SSH
tunnel), put a local reverse proxy in front of an HTTPS agent, or use a
TLS library (OpenSSL/libcurl) for real HTTPS.

## Prerequisites

- A C++17 compiler on Linux/macOS (g++/clang++)
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Build & run

```sh
g++ -std=c++17 -O2 -o status status.cpp
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> ./status
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.

> Full edition: the C++ helper lives in [`cpp/`](../../../cpp/).
