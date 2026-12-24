# PowerShell client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API with `Invoke-RestMethod`, prints both responses as JSON, and exits
`1` if either request fails or returns a non-2xx status.

## Prerequisites

- PowerShell 7+ (`pwsh`, any OS) or Windows PowerShell 5.1:
  https://learn.microsoft.com/powershell/scripting/install/installing-powershell
- A running agent (see `examples/install-agent.sh` in the project root)

## Run

```powershell
$env:SVP_AGENT_URL = "http://127.0.0.1:8787"   # default if unset
$env:SVP_AGENT_TOKEN = "your-agent-token"
pwsh ./status.ps1
$LASTEXITCODE
```

On Windows PowerShell 5.1 use `powershell -ExecutionPolicy Bypass -File .\status.ps1`
if script execution is restricted. Use an `https://` URL when the agent is
behind a TLS reverse proxy, so the token is not sent in clear text.
