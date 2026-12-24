# Secure VPN Panel — Elixir API client example (health + status check).
# Stdlib only (:inets / :httpc). Usage:
#   SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=... elixir status.exs

defmodule SvpStatus do
  def main do
    base =
      (System.get_env("SVP_AGENT_URL") || "http://127.0.0.1:8787")
      |> String.trim_trailing("/")

    token = System.get_env("SVP_AGENT_TOKEN") || ""

    :ok = :inets.start()
    _ = :ssl.start()

    results = [
      get(base <> "/api/health", []),
      get(base <> "/api/status", [{~c"authorization", String.to_charlist("Bearer " <> token)}])
    ]

    if Enum.all?(results), do: System.halt(0), else: System.halt(1)
  end

  defp get(url, headers) do
    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: 15_000], []) do
      {:ok, {{_version, code, _reason}, _headers, body}} ->
        IO.puts("#{url} -> HTTP #{code}")
        IO.puts(to_string(body))
        code == 200

      {:error, reason} ->
        IO.puts(:stderr, "request failed for #{url}: #{inspect(reason)}")
        false
    end
  end
end

SvpStatus.main()
