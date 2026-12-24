# F# client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
.NET stdlib only (`HttpClient`) — no NuGet packages.

## Prerequisites

- .NET SDK 6+ (includes F# Interactive, `dotnet fsi`): https://dotnet.microsoft.com/download
- A running agent (see `examples/install-agent.sh` in the project root)

## Run

```sh
export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
dotnet fsi Status.fsx
echo "exit code: $?"
```

On Windows PowerShell, set the variables with `$env:SVP_AGENT_URL = "..."` and
`$env:SVP_AGENT_TOKEN = "..."` instead. Use an `https://` URL when the agent is
behind a TLS reverse proxy, so the token is not sent in clear text.
