// Secure VPN Panel — C# edition (v2.0.0)
//
// A small command-line client for the Secure VPN Panel agent API
// (see ../backend/agent.py) plus a local WireGuard client-config
// generator. This program is a CLI/helper only: it is NOT a VPN
// server and it does not create a tunnel by itself. For the API
// commands, the Python (or Node) agent must be running on your VPS
// next to WireGuard; for gen-config, everything happens locally.
//
// .NET 8, base class library only (HttpClient, System.Text.Json).
// No external NuGet packages.
//
// Exit codes: 0 = success, 1 = runtime/API error, 2 = usage error.
// The agent token is read from SVP_AGENT_TOKEN or --token and is
// never printed or logged.

using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace SecureVpnPanel;

internal static class Program
{
    private const string Version = "2.0.0";
    private const string DefaultAgentUrl = "http://127.0.0.1:8787";
    private static readonly TimeSpan RequestTimeout = TimeSpan.FromSeconds(15);

    private static async Task<int> Main(string[] args)
    {
        try
        {
            return await RunAsync(args).ConfigureAwait(false);
        }
        catch (CliException ex)
        {
            Console.Error.WriteLine("error: " + ex.Message);
            if (ex.ExitCode == 2)
                Console.Error.WriteLine("Run 'SecureVpnPanel help' for usage.");
            return ex.ExitCode;
        }
        catch (Exception ex)
        {
            // Last-resort guard: report the failure, never a stack dump
            // (and never anything that could contain the token).
            Console.Error.WriteLine($"error: unexpected failure ({ex.GetType().Name}): {ex.Message}");
            return 1;
        }
    }

    private static async Task<int> RunAsync(string[] args)
    {
        if (args.Length == 0)
            throw new CliException("no command given.", 2);

        if (args[0] is "help" or "-h" or "--help")
        {
            PrintHelp();
            return 0;
        }
        if (args[0] is "version" or "--version" or "-v")
        {
            Console.WriteLine($"SecureVpnPanel (C# edition) {Version}");
            return 0;
        }

        var options = new Options();
        List<string> rest = ExtractGlobalOptions(args, options);
        if (rest.Count == 0)
            throw new CliException("no command given.", 2);

        string command = rest[0].ToLowerInvariant();
        List<string> cmdArgs = rest.Skip(1).ToList();

        switch (command)
        {
            case "help":
                PrintHelp();
                return 0;
            case "version":
                Console.WriteLine($"SecureVpnPanel (C# edition) {Version}");
                return 0;
            case "status":
                RequireNoArgs(command, cmdArgs);
                return await StatusAsync(options).ConfigureAwait(false);
            case "peers":
                RequireNoArgs(command, cmdArgs);
                return await PeersAsync(options).ConfigureAwait(false);
            case "logs":
                RequireNoArgs(command, cmdArgs);
                return await LogsAsync(options).ConfigureAwait(false);
            case "add-peer":
                return await AddPeerAsync(options, cmdArgs).ConfigureAwait(false);
            case "remove-peer":
                return await RemovePeerAsync(options, cmdArgs).ConfigureAwait(false);
            case "gen-config":
                return GenConfig(cmdArgs);
            case "validate-key":
                return ValidateKeyCommand(cmdArgs);
            default:
                throw new CliException($"unknown command '{rest[0]}'.", 2);
        }
    }

    // ------------------------------------------------------------------
    // Options / argument parsing
    // ------------------------------------------------------------------

    private sealed class Options
    {
        public string Url { get; set; } =
            Environment.GetEnvironmentVariable("SVP_AGENT_URL") ?? DefaultAgentUrl;
        public string? Token { get; set; } =
            Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN");
        public bool Json { get; set; }
    }

    /// <summary>
    /// Pulls the global flags (--url, --token, --json) out of the
    /// argument list wherever they appear, so both
    /// "status --url ..." and "--url ... status" work.
    /// </summary>
    private static List<string> ExtractGlobalOptions(string[] args, Options options)
    {
        var rest = new List<string>();
        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (arg == "--json")
            {
                options.Json = true;
            }
            else if (arg == "--url" || arg == "--token")
            {
                if (i + 1 >= args.Length)
                    throw new CliException($"{arg} needs a value.", 2);
                SetGlobalOption(options, arg, args[++i]);
            }
            else if (arg.StartsWith("--url=", StringComparison.Ordinal))
            {
                SetGlobalOption(options, "--url", arg.Substring("--url=".Length));
            }
            else if (arg.StartsWith("--token=", StringComparison.Ordinal))
            {
                SetGlobalOption(options, "--token", arg.Substring("--token=".Length));
            }
            else
            {
                rest.Add(arg);
            }
        }
        return rest;
    }

    private static void SetGlobalOption(Options options, string flag, string value)
    {
        if (flag == "--url")
            options.Url = value;
        else
            options.Token = value;
    }

    private static void RequireNoArgs(string command, List<string> cmdArgs)
    {
        if (cmdArgs.Count > 0)
            throw new CliException($"'{command}' takes no arguments (got '{cmdArgs[0]}').", 2);
    }

    /// <summary>
    /// Validates the agent URL and token before any request is made.
    /// Returns the normalized base URL (no trailing slash).
    /// </summary>
    private static string RequireAgent(Options options)
    {
        if (!Uri.TryCreate(options.Url, UriKind.Absolute, out Uri? uri)
            || (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps))
        {
            throw new CliException(
                $"invalid agent URL '{options.Url}'. Expected something like https://vpn.example.com or http://127.0.0.1:8787 (set SVP_AGENT_URL or --url).", 2);
        }
        if (!string.IsNullOrEmpty(uri.UserInfo))
            throw new CliException("do not put credentials in the agent URL; use SVP_AGENT_TOKEN or --token for the token.", 2);
        if (!string.IsNullOrEmpty(uri.Query) || !string.IsNullOrEmpty(uri.Fragment))
            throw new CliException("the agent URL must not contain a query string or fragment.", 2);
        if (string.IsNullOrWhiteSpace(options.Token))
        {
            throw new CliException(
                "no agent token. Set the SVP_AGENT_TOKEN environment variable (preferred) or pass --token. The token must match the one the agent on your VPS was started with.", 2);
        }
        if (uri.Scheme == Uri.UriSchemeHttp && !uri.IsLoopback)
        {
            Console.Error.WriteLine(
                "warning: agent URL uses plain HTTP on a non-local address; the token would travel unencrypted. " +
                "Put the agent behind an HTTPS reverse proxy (see docs/vps-connection.md).");
        }
        return options.Url.TrimEnd('/');
    }

    private static string SafeOrigin(string baseUrl)
    {
        // Scheme + host + port only: never echo user-info or paths that
        // a user might have pasted credentials into.
        if (Uri.TryCreate(baseUrl, UriKind.Absolute, out Uri? uri))
            return $"{uri.Scheme}://{uri.Host}:{uri.Port}";
        return "the agent";
    }

    // ------------------------------------------------------------------
    // Agent API client
    // ------------------------------------------------------------------

    private static async Task<JsonElement> SendAsync(
        Options options, HttpMethod method, string path, object? body)
    {
        string baseUrl = RequireAgent(options);

        using var client = new HttpClient { Timeout = RequestTimeout };
        using var request = new HttpRequestMessage(method, baseUrl + path);
        request.Headers.Authorization =
            new AuthenticationHeaderValue("Bearer", options.Token!.Trim());
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Headers.UserAgent.ParseAdd($"SecureVpnPanel-CSharp/{Version}");
        if (body is not null)
        {
            string json = JsonSerializer.Serialize(body);
            request.Content = new StringContent(json, Encoding.UTF8, "application/json");
        }

        HttpResponseMessage response;
        string text;
        try
        {
            response = await client.SendAsync(request).ConfigureAwait(false);
            text = await response.Content.ReadAsStringAsync().ConfigureAwait(false);
        }
        catch (TaskCanceledException)
        {
            throw new CliException(
                $"request to {SafeOrigin(baseUrl)} timed out after {RequestTimeout.TotalSeconds:0} seconds. " +
                "Check that the agent is running on the VPS and reachable (firewall / reverse proxy).", 1);
        }
        catch (HttpRequestException ex)
        {
            throw new CliException(
                $"could not reach the agent at {SafeOrigin(baseUrl)} ({ex.Message}). " +
                "Check SVP_AGENT_URL, that the agent is running on the VPS, and your network/firewall.", 1);
        }

        using (response)
        {
            JsonElement root;
            bool parsed = TryParseJson(text, out root);

            if (!response.IsSuccessStatusCode)
            {
                string detail = parsed ? GetString(root, "error", "") : "";
                int code = (int)response.StatusCode;
                string message = code switch
                {
                    401 => "unauthorized (401): wrong or missing token. Check SVP_AGENT_TOKEN matches the token the agent was started with.",
                    404 => "not found (404): the agent does not know this endpoint. Check the agent URL (no extra path) and agent version.",
                    429 => "rate limited (429): too many requests to the agent; wait a minute and try again.",
                    >= 500 => $"agent error ({code}): the agent hit an internal problem; check 'logs' and the agent output on the VPS.",
                    _ => $"agent returned HTTP {code} ({response.ReasonPhrase}).",
                };
                if (detail.Length > 0 && code != 401)
                    message += " Agent said: " + detail;
                throw new CliException(message, 1);
            }

            if (!parsed)
                throw new CliException("the agent replied with invalid JSON; is SVP_AGENT_URL pointing at the agent (not the panel web page)?", 1);

            if (root.ValueKind == JsonValueKind.Object
                && root.TryGetProperty("ok", out JsonElement ok)
                && ok.ValueKind == JsonValueKind.False)
            {
                string detail = GetString(root, "error", "unknown agent error");
                throw new CliException("agent reported an error: " + detail, 1);
            }

            return root;
        }
    }

    private static bool TryParseJson(string text, out JsonElement root)
    {
        root = default;
        if (string.IsNullOrWhiteSpace(text))
            return false;
        try
        {
            using JsonDocument doc = JsonDocument.Parse(text);
            root = doc.RootElement.Clone();
            return true;
        }
        catch (JsonException)
        {
            return false;
        }
    }

    private static void PrintRawJson(JsonElement root)
    {
        var opts = new JsonSerializerOptions { WriteIndented = true };
        Console.WriteLine(JsonSerializer.Serialize(root, opts));
    }

    // ------------------------------------------------------------------
    // API commands
    // ------------------------------------------------------------------

    private static async Task<int> StatusAsync(Options options)
    {
        JsonElement root = await SendAsync(options, HttpMethod.Get, "/api/status", null)
            .ConfigureAwait(false);
        if (options.Json)
        {
            PrintRawJson(root);
            return 0;
        }

        Console.WriteLine("Secure VPN Panel agent status");
        Console.WriteLine($"  OK:             {(GetBool(root, "ok") ? "yes" : "no")}");
        Console.WriteLine($"  Agent version:  {GetString(root, "version", "unknown")}");
        long uptime = GetLong(root, "uptime_seconds", -1);
        Console.WriteLine($"  Uptime:         {(uptime >= 0 ? HumanizeDuration(uptime) : "unknown")}");
        Console.WriteLine($"  Load average:   {FormatLoadAverage(root)}");

        if (root.TryGetProperty("wireguard", out JsonElement wg)
            && wg.ValueKind == JsonValueKind.Object)
        {
            bool available = GetBool(wg, "available");
            string iface = GetString(wg, "interface", "wg0");
            long peerCount = GetLong(wg, "peer_count", 0);
            Console.WriteLine($"  WireGuard:      {(available ? "available" : "NOT available")} (interface {iface})");
            Console.WriteLine($"  Peers:          {peerCount}");
            if (!available)
                Console.WriteLine("  Note:           'wg' was not found or the interface is down on the VPS.");
            if (wg.TryGetProperty("peers", out JsonElement peers)
                && peers.ValueKind == JsonValueKind.Array
                && peers.GetArrayLength() > 0)
            {
                Console.WriteLine();
                PrintPeersTable(peers);
            }
        }
        return 0;
    }

    private static async Task<int> PeersAsync(Options options)
    {
        JsonElement root = await SendAsync(options, HttpMethod.Get, "/api/peers", null)
            .ConfigureAwait(false);
        if (options.Json)
        {
            PrintRawJson(root);
            return 0;
        }

        bool available = GetBool(root, "wireguard_available");
        Console.WriteLine($"WireGuard available on agent: {(available ? "yes" : "no")}");
        if (!available)
            Console.WriteLine("('wg' not found or interface down on the VPS; peer list may be empty.)");

        if (root.TryGetProperty("peers", out JsonElement peers)
            && peers.ValueKind == JsonValueKind.Array)
        {
            Console.WriteLine($"Peers: {peers.GetArrayLength()}");
            Console.WriteLine();
            PrintPeersTable(peers);
        }
        else
        {
            Console.WriteLine("Peers: 0");
        }
        return 0;
    }

    private static async Task<int> LogsAsync(Options options)
    {
        JsonElement root = await SendAsync(options, HttpMethod.Get, "/api/logs", null)
            .ConfigureAwait(false);
        if (options.Json)
        {
            PrintRawJson(root);
            return 0;
        }

        if (root.TryGetProperty("logs", out JsonElement logs)
            && logs.ValueKind == JsonValueKind.Array)
        {
            long count = GetLong(root, "count", logs.GetArrayLength());
            Console.WriteLine($"Agent logs ({count} entr{(count == 1 ? "y" : "ies")}):");
            if (logs.GetArrayLength() == 0)
                Console.WriteLine("  (no log entries yet)");
            foreach (JsonElement line in logs.EnumerateArray())
                Console.WriteLine("  " + (line.ValueKind == JsonValueKind.String
                    ? line.GetString()
                    : line.ToString()));
        }
        else
        {
            Console.WriteLine("Agent logs: (none returned)");
        }
        return 0;
    }

    private static async Task<int> AddPeerAsync(Options options, List<string> cmdArgs)
    {
        if (cmdArgs.Count < 2)
            throw new CliException("usage: add-peer <publicKey> <allowedIps> [name]   e.g. add-peer <44-char-key> 10.8.0.2/32 phone", 2);

        string publicKey = cmdArgs[0].Trim();
        string allowedIps = cmdArgs[1].Trim();
        string name = cmdArgs.Count > 2 ? string.Join(" ", cmdArgs.Skip(2)).Trim() : "";

        if (!TryValidateKey(publicKey, out string keyReason))
            throw new CliException($"invalid public key: {keyReason}", 2);
        if (!IsValidCidrList(allowedIps, out string cidrReason))
            throw new CliException($"invalid allowed IPs '{allowedIps}': {cidrReason} (expected e.g. 10.8.0.2/32)", 2);
        if (name.Length > 80)
        {
            Console.Error.WriteLine("warning: peer name longer than 80 characters; truncating (the agent does the same).");
            name = name.Substring(0, 80);
        }

        var body = new Dictionary<string, string>
        {
            ["public_key"] = publicKey,
            ["allowed_ips"] = allowedIps,
        };
        if (name.Length > 0)
            body["name"] = name;

        JsonElement root = await SendAsync(options, HttpMethod.Post, "/api/peers", body)
            .ConfigureAwait(false);
        if (options.Json)
        {
            PrintRawJson(root);
        }
        else
        {
            Console.WriteLine("Peer added.");
            Console.WriteLine($"  Public key:  {GetString(root, "public_key", publicKey)}");
            Console.WriteLine($"  Allowed IPs: {GetString(root, "allowed_ips", allowedIps)}");
            if (name.Length > 0)
                Console.WriteLine($"  Name:        {name}");
            PrintAppliedPersisted(root);
        }
        return AppliedOrPersistedFailed(root) ? 1 : 0;
    }

    private static async Task<int> RemovePeerAsync(Options options, List<string> cmdArgs)
    {
        if (cmdArgs.Count != 1)
            throw new CliException("usage: remove-peer <publicKey>", 2);

        string publicKey = cmdArgs[0].Trim();
        if (!TryValidateKey(publicKey, out string keyReason))
            throw new CliException($"invalid public key: {keyReason}", 2);

        string path = "/api/peers/" + Uri.EscapeDataString(publicKey);
        JsonElement root = await SendAsync(options, HttpMethod.Delete, path, null)
            .ConfigureAwait(false);
        if (options.Json)
        {
            PrintRawJson(root);
        }
        else
        {
            Console.WriteLine("Peer removed.");
            Console.WriteLine($"  Public key:  {GetString(root, "public_key", publicKey)}");
            PrintAppliedPersisted(root);
        }
        return AppliedOrPersistedFailed(root) ? 1 : 0;
    }

    private static void PrintAppliedPersisted(JsonElement root)
    {
        string applied = GetString(root, "applied", "unknown");
        string persisted = GetString(root, "persisted", "unknown");
        Console.WriteLine($"  Applied:     {applied}{AppliedHint(applied)}");
        Console.WriteLine($"  Persisted:   {persisted}{PersistedHint(persisted)}");
    }

    private static string AppliedHint(string applied) => applied switch
    {
        "live" => " (running WireGuard interface updated)",
        "wireguard-unavailable" => " (WireGuard not available on the VPS; nothing applied live)",
        _ => applied.StartsWith("error", StringComparison.Ordinal)
            ? " (the agent could not apply this live; see logs)"
            : "",
    };

    private static string PersistedHint(string persisted) => persisted switch
    {
        "saved" => " (written to the server wg config)",
        "not-configured" => " (SVP_WG_CONF not set on the agent; change is live-only and lost on restart)",
        _ => persisted.StartsWith("error", StringComparison.Ordinal)
            ? " (could not write the server wg config; see logs)"
            : "",
    };

    private static bool AppliedOrPersistedFailed(JsonElement root)
    {
        // The agent answers HTTP 200 even when 'wg set' or the config
        // write failed; surface that as a non-zero exit code.
        return GetString(root, "applied", "").StartsWith("error", StringComparison.Ordinal)
            || GetString(root, "persisted", "").StartsWith("error", StringComparison.Ordinal);
    }

    // ------------------------------------------------------------------
    // validate-key (local, no agent needed)
    // ------------------------------------------------------------------

    private static int ValidateKeyCommand(List<string> cmdArgs)
    {
        if (cmdArgs.Count != 1)
            throw new CliException("usage: validate-key <key>", 2);

        string key = cmdArgs[0].Trim();
        if (TryValidateKey(key, out string reason))
        {
            Console.WriteLine("Valid WireGuard key: 44-character base64 decoding to 32 bytes.");
            return 0;
        }
        Console.Error.WriteLine($"Invalid WireGuard key: {reason}");
        return 1;
    }

    /// <summary>
    /// Same rule the agent enforces: 43 base64 characters + '=' padding,
    /// decoding to exactly 32 bytes.
    /// </summary>
    private static bool TryValidateKey(string key, out string reason)
    {
        if (key.Length != 44)
        {
            reason = $"must be exactly 44 characters (got {key.Length}). Generate one with 'wg genkey' / 'wg pubkey'.";
            return false;
        }
        if (key[43] != '=')
        {
            reason = "must end with '=' padding (a 32-byte WireGuard key always does).";
            return false;
        }
        for (int i = 0; i < 43; i++)
        {
            char c = key[i];
            bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
                || (c >= '0' && c <= '9') || c == '+' || c == '/';
            if (!ok)
            {
                reason = $"character '{c}' at position {i + 1} is not valid base64.";
                return false;
            }
        }
        try
        {
            byte[] decoded = Convert.FromBase64String(key);
            if (decoded.Length != 32)
            {
                reason = $"decodes to {decoded.Length} bytes, expected 32.";
                return false;
            }
        }
        catch (FormatException)
        {
            reason = "is not valid base64.";
            return false;
        }
        reason = "";
        return true;
    }

    // ------------------------------------------------------------------
    // gen-config (local WireGuard client .conf generation)
    // ------------------------------------------------------------------

    private sealed class GenConfigOptions
    {
        public string Name { get; set; } = "client";
        public string Address { get; set; } = "10.8.0.2/32";
        public string Dns { get; set; } = "1.1.1.1";
        public string? ServerKey { get; set; }
        public string? Endpoint { get; set; }
        public string AllowedIps { get; set; } = "0.0.0.0/0, ::/0";
        public int Keepalive { get; set; } = 25;
        public string? PrivateKey { get; set; }
        public string? Output { get; set; }
        public int? Mtu { get; set; }
        public bool Force { get; set; }
    }

    private static int GenConfig(List<string> cmdArgs)
    {
        var cfg = new GenConfigOptions();
        if (cmdArgs.Count == 0)
        {
            if (Console.IsInputRedirected)
            {
                throw new CliException(
                    "gen-config needs arguments when input is not a terminal, e.g. gen-config --name phone --server-key <key> --endpoint vpn.example.com:51820", 2);
            }
            PromptForConfig(cfg);
        }
        else
        {
            ParseGenConfigArgs(cmdArgs, cfg);
            var missing = new List<string>();
            if (string.IsNullOrWhiteSpace(cfg.ServerKey)) missing.Add("--server-key");
            if (string.IsNullOrWhiteSpace(cfg.Endpoint)) missing.Add("--endpoint");
            if (missing.Count > 0)
            {
                throw new CliException(
                    $"gen-config is missing required option(s): {string.Join(", ", missing)}. " +
                    "Or run 'gen-config' with no arguments for interactive prompts.", 2);
            }
        }

        ValidateGenConfig(cfg);

        string outputPath = cfg.Output ?? (SanitizeFileName(cfg.Name) + ".conf");
        if (File.Exists(outputPath) && !cfg.Force)
            throw new CliException($"'{outputPath}' already exists. Pass --force to overwrite or --output <path> to choose another file.", 1);

        string privateKeyLine = string.IsNullOrWhiteSpace(cfg.PrivateKey)
            ? "REPLACE_WITH_CLIENT_PRIVATE_KEY"
            : cfg.PrivateKey!.Trim();

        var sb = new StringBuilder();
        sb.AppendLine("# Secure VPN Panel - WireGuard client config");
        sb.AppendLine($"# Client: {cfg.Name}");
        sb.AppendLine("[Interface]");
        sb.AppendLine($"PrivateKey = {privateKeyLine}");
        sb.AppendLine($"Address = {cfg.Address.Trim()}");
        if (!string.IsNullOrWhiteSpace(cfg.Dns))
            sb.AppendLine($"DNS = {cfg.Dns.Trim()}");
        if (cfg.Mtu.HasValue)
            sb.AppendLine($"MTU = {cfg.Mtu.Value}");
        sb.AppendLine();
        sb.AppendLine("[Peer]");
        sb.AppendLine($"PublicKey = {cfg.ServerKey!.Trim()}");
        sb.AppendLine($"Endpoint = {cfg.Endpoint!.Trim()}");
        sb.AppendLine($"AllowedIPs = {cfg.AllowedIps.Trim()}");
        if (cfg.Keepalive > 0)
            sb.AppendLine($"PersistentKeepalive = {cfg.Keepalive}");

        try
        {
            File.WriteAllText(outputPath, sb.ToString(), new UTF8Encoding(false));
            TryRestrictFilePermissions(outputPath);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            throw new CliException($"could not write '{outputPath}': {ex.Message}", 1);
        }

        Console.WriteLine($"Wrote WireGuard client config: {outputPath}");
        Console.WriteLine($"  Client name: {cfg.Name}");
        Console.WriteLine($"  Address:     {cfg.Address.Trim()}");
        Console.WriteLine($"  Endpoint:    {cfg.Endpoint!.Trim()}");
        Console.WriteLine($"  AllowedIPs:  {cfg.AllowedIps.Trim()}");
        if (string.IsNullOrWhiteSpace(cfg.PrivateKey))
        {
            Console.WriteLine("  PrivateKey:  PLACEHOLDER - replace REPLACE_WITH_CLIENT_PRIVATE_KEY before use.");
            Console.WriteLine("               Generate a key pair with:  wg genkey | tee private.key | wg pubkey");
            Console.WriteLine("               Put the private key in this file and add the public key as a peer on the server");
            Console.WriteLine("               (panel, or: SecureVpnPanel add-peer <publicKey> " + cfg.Address.Trim() + " " + cfg.Name + ").");
        }
        else
        {
            Console.WriteLine("  PrivateKey:  written to the file (keep it secret; never share this .conf).");
            Console.WriteLine("  Next step:   add this client's PUBLIC key as a peer on the server");
            Console.WriteLine("               (derive it with: echo <privateKey> | wg pubkey).");
        }
        return 0;
    }

    private static void ParseGenConfigArgs(List<string> cmdArgs, GenConfigOptions cfg)
    {
        for (int i = 0; i < cmdArgs.Count; i++)
        {
            string arg = cmdArgs[i];
            string flag = arg;
            string? inlineValue = null;
            int eq = arg.IndexOf('=');
            if (arg.StartsWith("--", StringComparison.Ordinal) && eq > 2)
            {
                flag = arg.Substring(0, eq);
                inlineValue = arg.Substring(eq + 1);
            }

            string TakeValue()
            {
                if (inlineValue is not null)
                    return inlineValue;
                if (i + 1 >= cmdArgs.Count)
                    throw new CliException($"{flag} needs a value.", 2);
                return cmdArgs[++i];
            }

            switch (flag)
            {
                case "--name": cfg.Name = TakeValue(); break;
                case "--address": cfg.Address = TakeValue(); break;
                case "--dns": cfg.Dns = TakeValue(); break;
                case "--server-key": cfg.ServerKey = TakeValue(); break;
                case "--endpoint": cfg.Endpoint = TakeValue(); break;
                case "--allowed-ips": cfg.AllowedIps = TakeValue(); break;
                case "--private-key": cfg.PrivateKey = TakeValue(); break;
                case "--output":
                case "-o": cfg.Output = TakeValue(); break;
                case "--keepalive":
                    cfg.Keepalive = ParseIntOption(flag, TakeValue(), 0, 65535);
                    break;
                case "--mtu":
                    cfg.Mtu = ParseIntOption(flag, TakeValue(), 576, 9000);
                    break;
                case "--force":
                    if (inlineValue is not null)
                        throw new CliException("--force takes no value.", 2);
                    cfg.Force = true;
                    break;
                default:
                    throw new CliException(
                        $"unknown gen-config option '{arg}'. Known: --name --address --dns --server-key --endpoint --allowed-ips --keepalive --private-key --output --mtu --force.", 2);
            }
        }
    }

    private static int ParseIntOption(string flag, string value, int min, int max)
    {
        if (!int.TryParse(value, NumberStyles.Integer, CultureInfo.InvariantCulture, out int n)
            || n < min || n > max)
        {
            throw new CliException($"{flag} must be a whole number between {min} and {max} (got '{value}').", 2);
        }
        return n;
    }

    private static void PromptForConfig(GenConfigOptions cfg)
    {
        Console.WriteLine("Generate a WireGuard client config (press Enter to accept the default).");
        cfg.Name = Prompt("Client name", cfg.Name);
        cfg.Address = Prompt("Client address (CIDR)", cfg.Address);
        cfg.Dns = Prompt("DNS server(s), comma-separated, empty for none", cfg.Dns);
        cfg.ServerKey = PromptRequired("Server public key (44-char base64)");
        cfg.Endpoint = PromptRequired("Server endpoint (host:port)");
        cfg.AllowedIps = Prompt("Allowed IPs", cfg.AllowedIps);
        string keepalive = Prompt("Persistent keepalive seconds (0 = off)",
            cfg.Keepalive.ToString(CultureInfo.InvariantCulture));
        cfg.Keepalive = ParseIntOption("--keepalive", keepalive, 0, 65535);
        string privateKey = Prompt("Client private key (optional; empty = placeholder)", "");
        cfg.PrivateKey = privateKey.Length > 0 ? privateKey : null;
        string output = Prompt("Output file", SanitizeFileName(cfg.Name) + ".conf");
        cfg.Output = output;
    }

    private static string Prompt(string label, string defaultValue)
    {
        Console.Write(defaultValue.Length > 0 ? $"{label} [{defaultValue}]: " : $"{label}: ");
        string? line = Console.ReadLine();
        if (line is null)
            throw new CliException("input ended unexpectedly; no config written.", 2);
        line = line.Trim();
        return line.Length > 0 ? line : defaultValue;
    }

    private static string PromptRequired(string label)
    {
        while (true)
        {
            string value = Prompt(label, "");
            if (value.Length > 0)
                return value;
            Console.WriteLine("  (required - please enter a value)");
        }
    }

    private static void ValidateGenConfig(GenConfigOptions cfg)
    {
        if (string.IsNullOrWhiteSpace(cfg.Name))
            throw new CliException("--name must not be empty.", 2);
        if (!IsValidCidrList(cfg.Address, out string addressReason))
            throw new CliException($"invalid --address '{cfg.Address}': {addressReason} (expected e.g. 10.8.0.2/32)", 2);
        if (!IsValidCidrList(cfg.AllowedIps, out string allowedReason))
            throw new CliException($"invalid --allowed-ips '{cfg.AllowedIps}': {allowedReason} (expected e.g. \"0.0.0.0/0, ::/0\")", 2);
        if (!TryValidateKey(cfg.ServerKey!.Trim(), out string serverKeyReason))
            throw new CliException($"invalid --server-key: {serverKeyReason}", 2);
        if (!string.IsNullOrWhiteSpace(cfg.PrivateKey)
            && !TryValidateKey(cfg.PrivateKey.Trim(), out string privateKeyReason))
        {
            throw new CliException($"invalid --private-key: {privateKeyReason}", 2);
        }
        if (!IsValidEndpoint(cfg.Endpoint!.Trim(), out string endpointReason))
            throw new CliException($"invalid --endpoint '{cfg.Endpoint}': {endpointReason} (expected e.g. vpn.example.com:51820)", 2);
        if (!string.IsNullOrWhiteSpace(cfg.Dns) && !IsValidDnsList(cfg.Dns))
            throw new CliException($"invalid --dns '{cfg.Dns}': expected comma-separated IP addresses or hostnames, e.g. 1.1.1.1, 1.0.0.1", 2);
    }

    private static bool IsValidEndpoint(string endpoint, out string reason)
    {
        reason = "";
        int colon = endpoint.LastIndexOf(':');
        if (colon <= 0 || colon == endpoint.Length - 1)
        {
            reason = "must be in host:port form";
            return false;
        }
        string host = endpoint.Substring(0, colon).Trim('[', ']');
        string portText = endpoint.Substring(colon + 1);
        if (host.Length == 0 || host.Any(char.IsWhiteSpace))
        {
            reason = "host part is empty or contains spaces";
            return false;
        }
        if (!int.TryParse(portText, NumberStyles.Integer, CultureInfo.InvariantCulture, out int port)
            || port < 1 || port > 65535)
        {
            reason = "port must be a number between 1 and 65535";
            return false;
        }
        return true;
    }

    private static bool IsValidDnsList(string dns)
    {
        foreach (string part in dns.Split(','))
        {
            string entry = part.Trim();
            if (entry.Length == 0)
                return false;
            if (IPAddress.TryParse(entry, out _))
                continue;
            // Allow a plain hostname as a fallback.
            if (!Regex.IsMatch(entry, @"^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$"))
                return false;
        }
        return true;
    }

    private static string SanitizeFileName(string name)
    {
        var sb = new StringBuilder();
        foreach (char c in name.Trim())
        {
            bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
                || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.';
            sb.Append(ok ? c : '-');
        }
        string cleaned = sb.ToString().Trim('.', '-');
        return cleaned.Length > 0 ? cleaned : "client";
    }

    private static void TryRestrictFilePermissions(string path)
    {
        // A client .conf can contain a private key: owner-only on Unix.
        try
        {
            if (!OperatingSystem.IsWindows())
            {
                File.SetUnixFileMode(path,
                    UnixFileMode.UserRead | UnixFileMode.UserWrite);
            }
        }
        catch
        {
            // Best effort only; writing the file already succeeded.
        }
    }

    // ------------------------------------------------------------------
    // Shared validation / formatting helpers
    // ------------------------------------------------------------------

    private static bool IsValidCidrList(string value, out string reason)
    {
        reason = "";
        if (string.IsNullOrWhiteSpace(value))
        {
            reason = "must not be empty";
            return false;
        }
        foreach (string part in value.Split(','))
        {
            string entry = part.Trim();
            if (entry.Length == 0)
            {
                reason = "contains an empty entry (check commas)";
                return false;
            }
            string[] pieces = entry.Split('/');
            if (pieces.Length > 2 || !IPAddress.TryParse(pieces[0].Trim(), out IPAddress? ip))
            {
                reason = $"'{entry}' is not a valid IP address or CIDR range";
                return false;
            }
            if (pieces.Length == 2)
            {
                int maxPrefix = ip.AddressFamily == AddressFamily.InterNetworkV6 ? 128 : 32;
                if (!int.TryParse(pieces[1].Trim(), NumberStyles.Integer,
                        CultureInfo.InvariantCulture, out int prefix)
                    || prefix < 0 || prefix > maxPrefix)
                {
                    reason = $"'{entry}' has an invalid prefix length (0-{maxPrefix})";
                    return false;
                }
            }
        }
        return true;
    }

    private static void PrintPeersTable(JsonElement peers)
    {
        if (peers.GetArrayLength() == 0)
        {
            Console.WriteLine("(no peers)");
            return;
        }

        Console.WriteLine(
            $"{"#",-4}{"Public key",-21}{"Allowed IPs",-21}{"Endpoint",-25}{"Handshake",-17}{"RX",-11}{"TX",-11}{"Keepalive",-10}");
        Console.WriteLine(new string('-', 119));

        int index = 1;
        foreach (JsonElement peer in peers.EnumerateArray())
        {
            string key = GetString(peer, "public_key", "?");
            string shortKey = key.Length > 16 ? key.Substring(0, 16) + "..." : key;
            string allowed = Truncate(GetString(peer, "allowed_ips", "-"), 20);
            string endpoint = Truncate(GetString(peer, "endpoint", "-"), 24);
            if (endpoint.Length == 0)
                endpoint = "-";
            string handshake = FormatHandshake(GetLong(peer, "latest_handshake", 0));
            string rx = HumanizeBytes(GetLong(peer, "transfer_rx_bytes", 0));
            string tx = HumanizeBytes(GetLong(peer, "transfer_tx_bytes", 0));
            string keepalive = GetFlexibleString(peer, "persistent_keepalive", "-");

            Console.WriteLine(
                $"{index,-4}{shortKey,-21}{allowed,-21}{endpoint,-25}{handshake,-17}{rx,-11}{tx,-11}{keepalive,-10}");
            index++;
        }
        Console.WriteLine("(public keys shortened; re-run with --json for full values)");
    }

    private static string Truncate(string value, int maxLength)
    {
        return value.Length <= maxLength ? value : value.Substring(0, maxLength - 3) + "...";
    }

    private static string FormatHandshake(long unixSeconds)
    {
        if (unixSeconds <= 0)
            return "never";
        DateTimeOffset when = DateTimeOffset.FromUnixTimeSeconds(unixSeconds);
        TimeSpan age = DateTimeOffset.UtcNow - when;
        if (age.TotalSeconds < 0)
            return "just now";
        if (age.TotalSeconds < 60)
            return $"{(long)age.TotalSeconds}s ago";
        if (age.TotalMinutes < 60)
            return $"{(long)age.TotalMinutes}m ago";
        if (age.TotalHours < 48)
            return $"{age.TotalHours:0.#}h ago";
        return $"{(long)age.TotalDays}d ago";
    }

    private static string HumanizeBytes(long bytes)
    {
        if (bytes < 0)
            return "-";
        string[] units = { "B", "KiB", "MiB", "GiB", "TiB", "PiB" };
        double value = bytes;
        int unit = 0;
        while (value >= 1024 && unit < units.Length - 1)
        {
            value /= 1024;
            unit++;
        }
        return unit == 0
            ? $"{bytes} B"
            : value.ToString("0.#", CultureInfo.InvariantCulture) + " " + units[unit];
    }

    private static string HumanizeDuration(long totalSeconds)
    {
        long days = totalSeconds / 86400;
        long hours = totalSeconds % 86400 / 3600;
        long minutes = totalSeconds % 3600 / 60;
        long seconds = totalSeconds % 60;
        if (days > 0)
            return $"{days}d {hours}h {minutes}m";
        if (hours > 0)
            return $"{hours}h {minutes}m {seconds}s";
        if (minutes > 0)
            return $"{minutes}m {seconds}s";
        return $"{seconds}s";
    }

    private static string FormatLoadAverage(JsonElement root)
    {
        if (!root.TryGetProperty("load_average", out JsonElement load)
            || load.ValueKind != JsonValueKind.Array
            || load.GetArrayLength() == 0)
        {
            return "n/a";
        }
        var parts = new List<string>();
        foreach (JsonElement item in load.EnumerateArray())
        {
            parts.Add(item.ValueKind == JsonValueKind.Number
                ? item.GetDouble().ToString("0.00", CultureInfo.InvariantCulture)
                : item.ToString());
        }
        return string.Join(" ", parts) + "  (1 / 5 / 15 min)";
    }

    private static string GetString(JsonElement obj, string name, string fallback)
    {
        if (obj.ValueKind == JsonValueKind.Object
            && obj.TryGetProperty(name, out JsonElement value)
            && value.ValueKind == JsonValueKind.String)
        {
            return value.GetString() ?? fallback;
        }
        return fallback;
    }

    private static string GetFlexibleString(JsonElement obj, string name, string fallback)
    {
        if (obj.ValueKind == JsonValueKind.Object
            && obj.TryGetProperty(name, out JsonElement value))
        {
            return value.ValueKind switch
            {
                JsonValueKind.String => value.GetString() ?? fallback,
                JsonValueKind.Number => value.ToString(),
                _ => fallback,
            };
        }
        return fallback;
    }

    private static long GetLong(JsonElement obj, string name, long fallback)
    {
        if (obj.ValueKind == JsonValueKind.Object
            && obj.TryGetProperty(name, out JsonElement value)
            && value.ValueKind == JsonValueKind.Number
            && value.TryGetInt64(out long n))
        {
            return n;
        }
        return fallback;
    }

    private static bool GetBool(JsonElement obj, string name)
    {
        return obj.ValueKind == JsonValueKind.Object
            && obj.TryGetProperty(name, out JsonElement value)
            && value.ValueKind == JsonValueKind.True;
    }

    // ------------------------------------------------------------------
    // Help
    // ------------------------------------------------------------------

    private static void PrintHelp()
    {
        Console.WriteLine($"""
            SecureVpnPanel (C# edition) {Version} - CLI client for the Secure VPN Panel agent

            This is a helper/CLI only, not a VPN server. The API commands talk to the
            agent (Python or Node) running on your VPS next to WireGuard; gen-config
            and validate-key work fully offline.

            Usage:
              SecureVpnPanel <command> [arguments] [--url <url>] [--token <token>] [--json]

            Commands:
              status                                Agent + WireGuard status summary
              peers                                 List WireGuard peers (handshake, traffic)
              logs                                  Recent agent audit-log entries
              add-peer <publicKey> <allowedIps> [name]
                                                    Add a peer, e.g. add-peer <key> 10.8.0.2/32 phone
              remove-peer <publicKey>               Remove a peer
              gen-config [options]                  Write a WireGuard client .conf file
                                                    (no options = interactive prompts)
              validate-key <key>                    Check a 44-char base64 WireGuard key (offline)
              version                               Print version
              help                                  This help

            gen-config options:
              --name <name>            Client name (default: client; also the file name)
              --address <cidr>         Client tunnel address (default: 10.8.0.2/32)
              --dns <list>             DNS servers (default: 1.1.1.1; empty = omit)
              --server-key <key>       Server public key (required)
              --endpoint <host:port>   Server endpoint (required)
              --allowed-ips <list>     Default: 0.0.0.0/0, ::/0 (full tunnel)
              --keepalive <seconds>    PersistentKeepalive (default: 25; 0 = omit)
              --private-key <key>      Client private key (optional; placeholder if omitted)
              --mtu <n>                Optional MTU
              --output <path>, -o      Output file (default: <name>.conf)
              --force                  Overwrite the output file if it exists

            Agent connection:
              SVP_AGENT_URL     Agent base URL (default: {DefaultAgentUrl})
              SVP_AGENT_TOKEN   Agent token (must match the agent on the VPS)
              --url / --token   Same, as flags. Prefer the environment variables:
                                flags can leak into shell history / process lists.
              --json            Print the raw JSON response instead of the summary.

            The token is never printed. Requests time out after 15 seconds.
            Exit codes: 0 = success, 1 = runtime/API error, 2 = usage error.

            Examples:
              export SVP_AGENT_URL=https://vpn.example.com
              export SVP_AGENT_TOKEN=<token-from-your-vps>
              dotnet run -- status
              dotnet run -- add-peer <publicKey> 10.8.0.2/32 phone
              dotnet run -- gen-config --name phone --server-key <serverPublicKey> --endpoint vpn.example.com:51820
            """);
    }

    private sealed class CliException : Exception
    {
        public CliException(string message, int exitCode) : base(message)
        {
            ExitCode = exitCode;
        }

        public int ExitCode { get; }
    }
}
