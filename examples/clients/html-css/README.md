# HTML/CSS — agent console page

A complete agent client as a single static page (`index.html` +
`style.css`, plain CSS, small inline `fetch` script — no framework,
no build step). This is the same stack as the main web panel, scoped
to one agent.

## Run

Open `index.html` in a browser, or serve the folder:

```bash
python3 -m http.server   # http://localhost:8000
```

Enter the agent base URL (remembered in `localStorage`) and the
agent token (memory only, never stored), then:

| Section | Requests |
|---|---|
| Read | `GET /api/health` (public), `GET /api/status`, `GET /api/peers`, `GET /api/logs` |
| Add peer | `POST /api/peers` with public key, allowed IPs, optional name |
| Remove peer | `DELETE /api/peers/<url-encoded pubkey>` (with confirm) |
| Subscription | `GET /sub/<token>?format=plain\|clash\|singbox`, plus copy/download of the result |

The subscription token is also memory-only and is redacted from the
output header (`/sub/[token]`).

## CORS note

Browsers enforce CORS: if this page is served from a different
origin than the agent, requests fail unless the agent allows the
origin. Serve the page from the same origin/reverse proxy as the
agent, or set `SVP_CORS_ORIGINS` on the agent to the page's origin.
Never expose the agent plain-HTTP to the internet to make this work —
put it behind HTTPS (see `../../docs/vps-connection.md`).
