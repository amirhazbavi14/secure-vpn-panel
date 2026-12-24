' Secure VPN Panel - Visual Basic .NET API client example (health + status).
' .NET stdlib only (HttpClient). See README.md for project creation commands.
Imports System
Imports System.Net.Http
Imports System.Net.Http.Headers
Imports System.Threading.Tasks

Module Program
    Sub Main()
        Environment.ExitCode = RunAsync().GetAwaiter().GetResult()
    End Sub

    Private Async Function RunAsync() As Task(Of Integer)
        Dim baseUrl As String = Environment.GetEnvironmentVariable("SVP_AGENT_URL")
        If String.IsNullOrEmpty(baseUrl) Then baseUrl = "http://127.0.0.1:8787"
        baseUrl = baseUrl.TrimEnd("/"c)

        Dim token As String = Environment.GetEnvironmentVariable("SVP_AGENT_TOKEN")
        If token Is Nothing Then token = ""

        Using client As New HttpClient()
            client.Timeout = TimeSpan.FromSeconds(15)
            Dim health As Boolean = Await GetAsync(client, baseUrl & "/api/health", Nothing)
            Dim status As Boolean = Await GetAsync(client, baseUrl & "/api/status", token)
            Return If(health AndAlso status, 0, 1)
        End Using
    End Function

    Private Async Function GetAsync(client As HttpClient, url As String, token As String) As Task(Of Boolean)
        Try
            Using req As New HttpRequestMessage(HttpMethod.Get, url)
                If token IsNot Nothing Then
                    req.Headers.Authorization = New AuthenticationHeaderValue("Bearer", token)
                End If
                Using resp As HttpResponseMessage = Await client.SendAsync(req)
                    Dim body As String = Await resp.Content.ReadAsStringAsync()
                    Console.WriteLine("{0} -> HTTP {1}", url, CInt(resp.StatusCode))
                    Console.WriteLine(body)
                    Return resp.IsSuccessStatusCode
                End Using
            End Using
        Catch ex As Exception
            Console.Error.WriteLine("request failed for {0}: {1}", url, ex.Message)
            Return False
        End Try
    End Function
End Module
