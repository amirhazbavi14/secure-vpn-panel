# C# API client example

`Status.cs` calls `GET /api/health` (public) and `GET /api/status`
(`Authorization: Bearer $SVP_AGENT_TOKEN`) on the agent, prints both JSON
responses, and exits `1` on any failure. Standard library only
(`System.Net.Http`), no NuGet packages. It uses top-level statements, so
it drops straight into a console project as `Program.cs`.

## Prerequisites

- .NET 6 SDK or newer (or the `dotnet-script` tool)
- A running agent (see [`backend/`](../../../backend/) or
  [`backend-node/`](../../../backend-node/))

## Run

With [dotnet-script](https://github.com/dotnet-script/dotnet-script):

```sh
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> dotnet script Status.cs
```

Or as a plain console project (no extra tooling):

```sh
dotnet new console -o status-client
cp Status.cs status-client/Program.cs
SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> dotnet run --project status-client
```

`SVP_AGENT_URL` defaults to `http://127.0.0.1:8787`.

> Full edition: the C# CLI lives in [`csharp/`](../../../csharp/).
