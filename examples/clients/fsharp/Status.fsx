// Secure VPN Panel - complete F# client for the agent API.
// .NET stdlib only (HttpClient). Subcommands: health, status, peers, logs,
// add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
// sub <token> [plain|clash|singbox], --help.
// Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
// (Bearer for /api/* except public health; never printed).
// Run: dotnet fsi Status.fsx health
// Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
open System
open System.Net.Http
open System.Net.Http.Headers
open System.Text
open System.Text.Json

let usage =
    "Usage: dotnet fsi Status.fsx <command> [args]\n"
    + "  health | status | peers | logs\n"
    + "  add-peer <pubkey> <allowed-ips> [name]\n"
    + "  remove-peer <pubkey>\n"
    + "  sub <token> [plain|clash|singbox]\n"
    + "  --help\n"
    + "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"

let baseUrl =
    (Environment.GetEnvironmentVariable("SVP_AGENT_URL")
     |> Option.ofObj
     |> Option.filter (fun s -> s.Length > 0)
     |> Option.defaultValue "http://127.0.0.1:8787").TrimEnd('/')

let token =
    Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN")
    |> Option.ofObj
    |> Option.defaultValue ""

let client = new HttpClient(Timeout = TimeSpan.FromSeconds(15.0))

let request (method: string) (path: string) (auth: bool)
            (payload: Map<string, string> option) =
    task {
        if auth && token.Length = 0 then
            eprintfn "error: SVP_AGENT_TOKEN is not set (required for this command)"
            return 2
        else
            try
                use req = new HttpRequestMessage(new HttpMethod(method), baseUrl + path)
                req.Headers.Accept.Add(MediaTypeWithQualityHeaderValue("application/json"))
                if auth then
                    req.Headers.Authorization <- AuthenticationHeaderValue("Bearer", token)
                payload
                |> Option.iter (fun p ->
                    req.Content <- new StringContent(
                        JsonSerializer.Serialize(p), Encoding.UTF8, "application/json"))
                use! resp = client.SendAsync(req)
                let! body = resp.Content.ReadAsStringAsync()
                let shown =
                    try
                        use doc = JsonDocument.Parse(body)
                        JsonSerializer.Serialize(
                            doc.RootElement,
                            JsonSerializerOptions(WriteIndented = true))
                    with _ -> body.TrimEnd('\n')
                if resp.IsSuccessStatusCode then
                    if shown.Length > 0 then printfn "%s" shown
                    return 0
                else
                    eprintfn "error: %s %s -> HTTP %d" method
                        (path.Split('?').[0]) (int resp.StatusCode)
                    if shown.Length > 0 then eprintfn "%s" shown
                    return 1
            with ex ->
                eprintfn "error: cannot reach agent at %s: %s" baseUrl ex.Message
                return 1
    }

// fsi.CommandLineArgs.[0] is the script path; the rest are our arguments.
let argv =
    fsi.CommandLineArgs
    |> Array.skip 1
    |> Array.toList

let run () =
    task {
        match argv with
        | [] | ["-h"] | ["--help"] | ["help"] ->
            printfn "%s" usage
            return if argv.IsEmpty then 2 else 0
        | ["health"] -> return! request "GET" "/api/health" false None
        | [cmd] when List.contains cmd [ "status"; "peers"; "logs" ] ->
            return! request "GET" ("/api/" + cmd) true None
        | "add-peer" :: pubkey :: allowed :: tail when tail.Length <= 1 ->
            let payload =
                Map.ofList
                    ([ "public_key", pubkey; "allowed_ips", allowed ]
                     @ (tail |> List.map (fun name -> "name", name)))
            return! request "POST" "/api/peers" true (Some payload)
        | [ "remove-peer"; pubkey ] ->
            return! request "DELETE"
                        ("/api/peers/" + Uri.EscapeDataString(pubkey)) true None
        | "sub" :: tok :: tail when tail.Length <= 1 ->
            let fmt = tail |> List.tryHead |> Option.defaultValue "plain"
            if List.contains fmt [ "plain"; "clash"; "singbox" ] then
                return! request "GET"
                            ("/sub/" + Uri.EscapeDataString(tok)
                             + "?format=" + fmt) false None
            else
                eprintfn "error: format must be plain, clash or singbox"
                return 2
        | _ ->
            eprintfn "%s" usage
            return 2
    }

Environment.Exit(run().GetAwaiter().GetResult())
