# Visual Basic .NET client example

Calls `GET /api/health` (public) and `GET /api/status` (Bearer token) on the
agent API, prints both responses, and exits `1` if either fails or is not HTTP 200.
.NET stdlib only (`HttpClient`) — no NuGet packages.

VB has no single-file script runner, so the file needs a small console project
around it. The commands below create one and swap in this file.

## Prerequisites

- .NET SDK 6+: https://dotnet.microsoft.com/download
- A running agent (see `examples/install-agent.sh` in the project root)

## Build and run

```sh
# from this directory (examples/clients/visual-basic/)
dotnet new console --language VB --name SvpStatus --output app
cp Status.vb app/Program.vb        # Windows: copy Status.vb app\Program.vb

export SVP_AGENT_URL="http://127.0.0.1:8787"   # default if unset
export SVP_AGENT_TOKEN="your-agent-token"
dotnet run --project app
echo "exit code: $?"
```

On Windows PowerShell, set the variables with `$env:SVP_AGENT_URL = "..."` and
`$env:SVP_AGENT_TOKEN = "..."` instead, and check `$LASTEXITCODE`.
To produce a standalone binary: `dotnet publish app -c Release`.
Use an `https://` URL when the agent is behind a TLS reverse proxy, so the
token is not sent in clear text.
