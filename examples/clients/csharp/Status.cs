// Secure VPN Panel — C# API client example (top-level statements, .NET 6+).
// Calls GET /api/health (public) and GET /api/status (Bearer token),
// prints both JSON responses, exits 1 on any failure. Stdlib only
// (System.Net.Http), no NuGet packages.
//
// Run it either way:
//   dotnet script Status.cs            (needs the dotnet-script tool)
//   # or drop this file into a console project as Program.cs:
//   dotnet new console -o status-client && cp Status.cs status-client/Program.cs
//   SVP_AGENT_URL=http://127.0.0.1:8787 SVP_AGENT_TOKEN=<token> dotnet run --project status-client
using System.Net.Http.Headers;
using System.Text.Json;

string baseUrl = (Environment.GetEnvironmentVariable("SVP_AGENT_URL") ?? "http://127.0.0.1:8787")
    .TrimEnd('/');
string token = Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN") ?? "";

using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };

async Task<bool> Get(string path, bool withToken)
{
    using var req = new HttpRequestMessage(HttpMethod.Get, baseUrl + path);
    req.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
    if (withToken)
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
    using var res = await http.SendAsync(req);
    string text = await res.Content.ReadAsStringAsync();
    Console.WriteLine($"GET {path} -> {(int)res.StatusCode}");
    try
    {
        using var doc = JsonDocument.Parse(text);
        Console.WriteLine(JsonSerializer.Serialize(doc.RootElement,
            new JsonSerializerOptions { WriteIndented = true }));
    }
    catch (JsonException)
    {
        Console.WriteLine(text);
    }
    return res.IsSuccessStatusCode;
}

if (token.Length == 0)
    Console.Error.WriteLine("warning: SVP_AGENT_TOKEN is not set; /api/status will fail");

try
{
    bool healthOk = await Get("/api/health", withToken: false);
    bool statusOk = await Get("/api/status", withToken: true);
    return (healthOk && statusOk) ? 0 : 1;
}
catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
{
    Console.Error.WriteLine($"error: cannot reach agent at {baseUrl}: {ex.Message}");
    return 1;
}
