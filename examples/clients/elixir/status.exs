# Secure VPN Panel - complete Elixir client for the agent API.
# Stdlib only (:inets/:httpc). Subcommands: health, status, peers, logs,
# add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
# sub <token> [plain|clash|singbox], --help.
# Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
# (Bearer for /api/* except public health; never printed).
# Run: elixir status.exs health
# Exit: 0 ok, 1 request/HTTP failure, 2 usage error.

defmodule SvpClient do
  @usage """
  Usage: elixir status.exs <command> [args]
    health | status | peers | logs
    add-peer <pubkey> <allowed-ips> [name]
    remove-peer <pubkey>
    sub <token> [plain|clash|singbox]
    --help
  Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
  """

  defp base do
    (System.get_env("SVP_AGENT_URL") || "http://127.0.0.1:8787")
    |> String.trim_trailing("/")
  end

  defp token, do: System.get_env("SVP_AGENT_TOKEN") || ""

  defp url_encode(s), do: URI.encode(s, &URI.char_unreserved?/1)

  defp json_escape(s) do
    s
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
    |> String.replace("\r", "\\r")
    |> String.replace("\t", "\\t")
  end

  defp request(method, path, auth, payload \\ nil) do
    if auth and token() == "" do
      IO.puts(:stderr, "error: SVP_AGENT_TOKEN is not set (required for this command)")
      2
    else
      headers = [{~c"accept", ~c"application/json"}]

      headers =
        if auth,
          do: [{~c"authorization", String.to_charlist("Bearer " <> token())} | headers],
          else: headers

      url = String.to_charlist(base() <> path)

      req =
        if payload do
          {url, headers, ~c"application/json", String.to_charlist(payload)}
        else
          {url, headers}
        end

      http_opts = [timeout: 15_000, connect_timeout: 15_000]

      # Verify TLS certificates for https:// URLs (httpc defaults are lax).
      http_opts =
        if String.starts_with?(base(), "https://") do
          Keyword.put(http_opts, :ssl,
            verify: :verify_peer,
            cacerts: :public_key.cacerts_get(),
            depth: 3,
            customize_hostname_check: [
              match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
            ])
        else
          http_opts
        end

      case :httpc.request(method, req, http_opts, body_format: :binary) do
        {:ok, {{_version, code, _reason}, _resp_headers, body}} ->
          shown = String.trim_trailing(body, "\n")

          if code >= 200 and code < 300 do
            if shown != "", do: IO.puts(shown)
            0
          else
            clean = path |> String.split("?") |> hd()
            IO.puts(:stderr, "error: #{method |> Atom.to_string() |> String.upcase()} #{clean} -> HTTP #{code}")
            if shown != "", do: IO.puts(:stderr, shown)
            1
          end

        {:error, reason} ->
          IO.puts(:stderr, "error: cannot reach agent at #{base()}: #{inspect(reason)}")
          1
      end
    end
  end

  def main(argv) do
    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, _} = Application.ensure_all_started(:ssl)

    code =
      case argv do
        [] ->
          IO.puts(@usage)
          2

        [flag] when flag in ["-h", "--help", "help"] ->
          IO.puts(@usage)
          0

        ["health"] ->
          request(:get, "/api/health", false)

        [cmd] when cmd in ["status", "peers", "logs"] ->
          request(:get, "/api/" <> cmd, true)

        ["add-peer", pubkey, allowed] ->
          payload =
            ~s({"public_key":"#{json_escape(pubkey)}","allowed_ips":"#{json_escape(allowed)}"})

          request(:post, "/api/peers", true, payload)

        ["add-peer", pubkey, allowed, name] ->
          payload =
            ~s({"public_key":"#{json_escape(pubkey)}","allowed_ips":"#{json_escape(allowed)}","name":"#{json_escape(name)}"})

          request(:post, "/api/peers", true, payload)

        ["remove-peer", pubkey] ->
          request(:delete, "/api/peers/" <> url_encode(pubkey), true)

        ["sub", sub_token] ->
          request(:get, "/sub/" <> url_encode(sub_token) <> "?format=plain", false)

        ["sub", sub_token, fmt] when fmt in ["plain", "clash", "singbox"] ->
          request(:get, "/sub/" <> url_encode(sub_token) <> "?format=" <> fmt, false)

        ["sub", _sub_token, _fmt] ->
          IO.puts(:stderr, "error: format must be plain, clash or singbox")
          2

        _ ->
          IO.puts(:stderr, @usage)
          2
      end

    System.halt(code)
  end
end

SvpClient.main(System.argv())
