// Secure VPN Panel — F# API client example (health + status check).
// .NET stdlib only (HttpClient). Usage:
//   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=... dotnet fsi Status.fsx
open System
open System.Net.Http
open System.Net.Http.Headers

let baseUrl =
    (Environment.GetEnvironmentVariable("SVP_AGENT_URL")
     |> Option.ofObj
     |> Option.defaultValue "http://127.0.0.1:8787")
        .TrimEnd('/')

let token =
    Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN")
    |> Option.ofObj
    |> Option.defaultValue ""

let get (client: HttpClient) (url: string) (useToken: bool) =
    task {
        try
            use req = new HttpRequestMessage(HttpMethod.Get, url)
            if useToken then
                req.Headers.Authorization <- AuthenticationHeaderValue("Bearer", token)
            use! resp = client.SendAsync(req)
            let! body = resp.Content.ReadAsStringAsync()
            printfn "%s -> HTTP %d" url (int resp.StatusCode)
            printfn "%s" body
            return resp.IsSuccessStatusCode
        with ex ->
            eprintfn "request failed for %s: %s" url ex.Message
            return false
    }

let run () =
    task {
        use client = new HttpClient(Timeout = TimeSpan.FromSeconds(15.0))
        let! health = get client (baseUrl + "/api/health") false
        let! status = get client (baseUrl + "/api/status") true
        return if health && status then 0 else 1
    }

Environment.Exit(run().GetAwaiter().GetResult())
