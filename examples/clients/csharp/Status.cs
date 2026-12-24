// Secure VPN Panel - complete C# client for the agent API (.NET 6+).
// Stdlib only (System.Net.Http, System.Text.Json), no NuGet packages.
// Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: dotnet script Status.cs -- health   (needs dotnet-script), or drop
// this file into a console project as Program.cs and `dotnet run -- health`.
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;

const string Usage = """
    Usage: Status <command> [args]
      health | status | peers | logs
      add-peer <pubkey> <allowed-ips> [name]
      remove-peer <pubkey>
      sub <token> [plain|clash|singbox]
      --help
    Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
    """;

string baseUrl = (Environment.GetEnvironmentVariable("SVP_AGENT_URL")
    ?? "http://127.0.0.1:8787").TrimEnd('/');
string token = Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN") ?? "";
using var http = new HttpClient { Timeout = TimeSpan.FromSeconds(15) };

async Task<int> Request(string method, string path, bool auth,
    Dictionary<string, string>? payload = null)
{
    if (auth && token.Length == 0)
    {
        Console.Error.WriteLine(
            "error: SVP_AGENT_TOKEN is not set (required for this command)");
        return 2;
    }
    using var req = new HttpRequestMessage(new HttpMethod(method), baseUrl + path);
    req.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
    if (auth)
        req.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
    if (payload is not null)
        req.Content = new StringContent(JsonSerializer.Serialize(payload),
            Encoding.UTF8, "application/json");
    HttpResponseMessage res;
    string text;
    try
    {
        res = await http.SendAsync(req);
        text = await res.Content.ReadAsStringAsync();
    }
    catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
    {
        Console.Error.WriteLine($"error: cannot reach agent at {baseUrl}: {ex.Message}");
        return 1;
    }
    using (res)
    {
        string shown = text.TrimEnd('\n');
        try
        {
            using var doc = JsonDocument.Parse(text);
            shown = JsonSerializer.Serialize(doc.RootElement,
                new JsonSerializerOptions { WriteIndented = true });
        }
        catch (JsonException) { /* raw body */ }
        if (res.IsSuccessStatusCode)
        {
            if (shown.Length > 0) Console.WriteLine(shown);
            return 0;
        }
        Console.Error.WriteLine(
            $"error: {method} {path.Split('?')[0]} -> HTTP {(int)res.StatusCode}");
        if (shown.Length > 0) Console.Error.WriteLine(shown);
        return 1;
    }
}

if (args.Length == 0 || args[0] is "-h" or "--help" or "help")
{
    Console.WriteLine(Usage);
    return args.Length == 0 ? 2 : 0;
}
string cmd = args[0];
string[] rest = args[1..];
int code = (cmd, rest.Length) switch
{
    ("health", 0) => await Request("GET", "/api/health", auth: false),
    ("status" or "peers" or "logs", 0) =>
        await Request("GET", "/api/" + cmd, auth: true),
    ("add-peer", 2 or 3) => await Request("POST", "/api/peers", auth: true,
        payload: rest.Length == 3
            ? new() { ["public_key"] = rest[0], ["allowed_ips"] = rest[1],
                      ["name"] = rest[2] }
            : new() { ["public_key"] = rest[0], ["allowed_ips"] = rest[1] }),
    ("remove-peer", 1) => await Request("DELETE",
        "/api/peers/" + Uri.EscapeDataString(rest[0]), auth: true),
    ("sub", 1 or 2) => rest.Length == 2 &&
            rest[1] is not ("plain" or "clash" or "singbox")
        ? BadFormat()
        : await Request("GET",
            "/sub/" + Uri.EscapeDataString(rest[0]) +
            "?format=" + (rest.Length == 2 ? rest[1] : "plain"), auth: false),
    _ => -1,
};
if (code < 0)
{
    Console.Error.WriteLine(Usage);
    return 2;
}
return code;

int BadFormat()
{
    Console.Error.WriteLine("error: format must be plain, clash or singbox");
    return 2;
}
