# HTML + CSS status page example

A standalone status page (vanilla HTML/CSS/JS, no framework) that
fetches `GET /api/health` and the authenticated `GET /api/status` from
a secure-vpn-panel agent. You type the agent base URL and token into
the page; the token is used for the `Authorization: Bearer` header and
is **never stored** (only the base URL is remembered in localStorage).

## Run

Serve the folder over HTTP (opening via `file://` usually fails, see
CORS below):

```sh
cd examples/clients/html-css
python3 -m http.server 8080
# open http://127.0.0.1:8080
```

Then enter the agent URL (default `http://127.0.0.1:8787`) and token,
and click **Check health** / **Check status**.

## CORS - read this first

Browsers block cross-origin `fetch` unless the server sends CORS
headers. The agent is meant to sit behind your reverse proxy, so:

- **Best:** serve this page from the same origin as the agent API
  (same scheme + host + port, e.g. both behind your HTTPS proxy).
  Then no CORS headers are needed at all.
- **Otherwise:** add CORS headers for this page's origin in your
  reverse proxy (e.g. nginx `add_header Access-Control-Allow-Origin
  https://your-page-origin;` plus handling the `OPTIONS` preflight
  for the `Authorization` header). Only allow origins you trust -
  anyone who can load the page still needs the token, but do not
  use `*` with credentials.
- `file://` pages send `Origin: null` and are blocked by most setups;
  use the local HTTP server above instead.

Mixed content also applies: an `https://` page cannot fetch an
`http://127.0.0.1:8787` agent in most browsers. Put the agent behind
HTTPS (as the docs recommend) or serve the page over plain HTTP on
localhost for testing.

The inline JavaScript was syntax-checked with `node --check` when this
example was written; the page itself was not run against a live agent
here.
