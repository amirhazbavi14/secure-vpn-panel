' Secure VPN Panel - complete Visual Basic .NET client for the agent API.
' .NET stdlib only (HttpClient). Subcommands: health, status, peers, logs,
' add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
' sub <token> [plain|clash|singbox], --help.
' Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
' (Bearer for /api/* except public health; never printed).
' Build: dotnet new console -lang VB -o status-client
'        cp Status.vb status-client/Program.vb
'        dotnet run --project status-client -- health
' Exit: 0 ok, 1 request/HTTP failure, 2 usage error.
Imports System
Imports System.Collections.Generic
Imports System.Linq
Imports System.Net.Http
Imports System.Net.Http.Headers
Imports System.Text
Imports System.Text.Json
Imports System.Threading.Tasks

Module Program
    Private Const Usage As String =
        "Usage: Status <command> [args]" & vbLf &
        "  health | status | peers | logs" & vbLf &
        "  add-peer <pubkey> <allowed-ips> [name]" & vbLf &
        "  remove-peer <pubkey>" & vbLf &
        "  sub <token> [plain|clash|singbox]" & vbLf &
        "  --help" & vbLf &
        "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN"

    Private ReadOnly BaseUrl As String = GetBaseUrl()
    Private ReadOnly Token As String =
        If(Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN"), "")
    Private ReadOnly Client As New HttpClient() With {
        .Timeout = TimeSpan.FromSeconds(15)}

    Private Function GetBaseUrl() As String
        Dim url As String = Environment.GetEnvironmentVariable("SVP_AGENT_URL")
        If String.IsNullOrEmpty(url) Then url = "http://127.0.0.1:8787"
        Return url.TrimEnd("/"c)
    End Function

    Sub Main(args As String())
        Environment.ExitCode = RunAsync(args).GetAwaiter().GetResult()
    End Sub

    Private Async Function RunAsync(args As String()) As Task(Of Integer)
        If args.Length = 0 OrElse args(0) = "-h" OrElse args(0) = "--help" _
                OrElse args(0) = "help" Then
            Console.WriteLine(Usage)
            Return If(args.Length = 0, 2, 0)
        End If
        Dim cmd As String = args(0)
        Dim rest As String() = args.Skip(1).ToArray()
        Select Case cmd
            Case "health"
                If rest.Length = 0 Then
                    Return Await RequestAsync("GET", "/api/health", False)
                End If
            Case "status", "peers", "logs"
                If rest.Length = 0 Then
                    Return Await RequestAsync("GET", "/api/" & cmd, True)
                End If
            Case "add-peer"
                If rest.Length = 2 OrElse rest.Length = 3 Then
                    Dim payload As New Dictionary(Of String, String) From {
                        {"public_key", rest(0)}, {"allowed_ips", rest(1)}}
                    If rest.Length = 3 Then payload("name") = rest(2)
                    Return Await RequestAsync("POST", "/api/peers", True, payload)
                End If
            Case "remove-peer"
                If rest.Length = 1 Then
                    Return Await RequestAsync("DELETE",
                        "/api/peers/" & Uri.EscapeDataString(rest(0)), True)
                End If
            Case "sub"
                If rest.Length = 1 OrElse rest.Length = 2 Then
                    Dim fmt As String = If(rest.Length = 2, rest(1), "plain")
                    If fmt <> "plain" AndAlso fmt <> "clash" _
                            AndAlso fmt <> "singbox" Then
                        Console.Error.WriteLine(
                            "error: format must be plain, clash or singbox")
                        Return 2
                    End If
                    Return Await RequestAsync("GET",
                        "/sub/" & Uri.EscapeDataString(rest(0)) &
                        "?format=" & fmt, False)
                End If
        End Select
        Console.Error.WriteLine(Usage)
        Return 2
    End Function

    Private Async Function RequestAsync(method As String, path As String,
            auth As Boolean,
            Optional payload As Dictionary(Of String, String) = Nothing) _
            As Task(Of Integer)
        If auth AndAlso Token.Length = 0 Then
            Console.Error.WriteLine(
                "error: SVP_AGENT_TOKEN is not set (required for this command)")
            Return 2
        End If
        Try
            Using req As New HttpRequestMessage(New HttpMethod(method),
                                                BaseUrl & path)
                req.Headers.Accept.Add(
                    New MediaTypeWithQualityHeaderValue("application/json"))
                If auth Then
                    req.Headers.Authorization =
                        New AuthenticationHeaderValue("Bearer", Token)
                End If
                If payload IsNot Nothing Then
                    req.Content = New StringContent(
                        JsonSerializer.Serialize(payload), Encoding.UTF8,
                        "application/json")
                End If
                Using resp As HttpResponseMessage =
                        Await Client.SendAsync(req)
                    Dim body As String = Await resp.Content.ReadAsStringAsync()
                    Dim shown As String = body.TrimEnd(ControlChars.Lf)
                    Try
                        Using doc As JsonDocument = JsonDocument.Parse(body)
                            shown = JsonSerializer.Serialize(doc.RootElement,
                                New JsonSerializerOptions With {
                                    .WriteIndented = True})
                        End Using
                    Catch ex As JsonException
                        ' keep raw body
                    End Try
                    If resp.IsSuccessStatusCode Then
                        If shown.Length > 0 Then Console.WriteLine(shown)
                        Return 0
                    End If
                    Console.Error.WriteLine("error: {0} {1} -> HTTP {2}",
                        method, path.Split("?"c)(0), CInt(resp.StatusCode))
                    If shown.Length > 0 Then Console.Error.WriteLine(shown)
                    Return 1
                End Using
            End Using
        Catch ex As Exception
            Console.Error.WriteLine("error: cannot reach agent at {0}: {1}",
                                    BaseUrl, ex.Message)
            Return 1
        End Try
    End Function
End Module
