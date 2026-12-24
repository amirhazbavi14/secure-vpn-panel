%% Secure VPN Panel - complete Erlang client for the agent API.
%% Stdlib only (inets/httpc). Subcommands: health, status, peers, logs,
%% add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
%% sub <token> [plain|clash|singbox], --help.
%% Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
%% (Bearer for /api/* except public health; never printed).
%% Compile & run as escript-style module:
%%   erlc status.erl
%%   erl -noshell -pa . -s status main health -s init stop
%% (arguments after "main" are passed as atoms; see README for a wrapper)
%% Exit: halt(0) ok, halt(1) request/HTTP failure, halt(2) usage error.
-module(status).
-export([main/1]).

-define(USAGE,
        "Usage: status <command> [args]\n"
        "  health | status | peers | logs\n"
        "  add-peer <pubkey> <allowed-ips> [name]\n"
        "  remove-peer <pubkey>\n"
        "  sub <token> [plain|clash|singbox]\n"
        "  --help\n"
        "Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN\n").

main(Args0) ->
    Args = [arg_to_list(A) || A <- Args0],
    case Args of
        [] ->
            io:format(?USAGE),
            halt(2);
        [Flag] when Flag =:= "-h"; Flag =:= "--help"; Flag =:= "help" ->
            io:format(?USAGE),
            halt(0);
        _ ->
            ok = inets:start(),
            _ = ssl:start(),
            halt(dispatch(Args))
    end.

%% escript passes strings; `erl -s status main health` passes atoms.
arg_to_list(A) when is_atom(A) -> atom_to_list(A);
arg_to_list(A) when is_list(A) -> A.

dispatch(["health"]) ->
    request(get, "/api/health", false, none);
dispatch([Cmd]) when Cmd =:= "status"; Cmd =:= "peers"; Cmd =:= "logs" ->
    request(get, "/api/" ++ Cmd, true, none);
dispatch(["add-peer", Pubkey, Allowed]) ->
    request(post, "/api/peers", true, payload(Pubkey, Allowed, none));
dispatch(["add-peer", Pubkey, Allowed, Name]) ->
    request(post, "/api/peers", true, payload(Pubkey, Allowed, Name));
dispatch(["remove-peer", Pubkey]) ->
    request(delete, "/api/peers/" ++ uri_string:quote(Pubkey), true, none);
dispatch(["sub", Token]) ->
    request(get, "/sub/" ++ uri_string:quote(Token) ++ "?format=plain",
            false, none);
dispatch(["sub", Token, Fmt])
  when Fmt =:= "plain"; Fmt =:= "clash"; Fmt =:= "singbox" ->
    request(get, "/sub/" ++ uri_string:quote(Token) ++ "?format=" ++ Fmt,
            false, none);
dispatch(["sub", _Token, _Fmt]) ->
    io:format(standard_error,
              "error: format must be plain, clash or singbox~n", []),
    2;
dispatch(_) ->
    io:format(standard_error, ?USAGE, []),
    2.

payload(Pubkey, Allowed, none) ->
    "{\"public_key\":\"" ++ json_escape(Pubkey) ++
        "\",\"allowed_ips\":\"" ++ json_escape(Allowed) ++ "\"}";
payload(Pubkey, Allowed, Name) ->
    "{\"public_key\":\"" ++ json_escape(Pubkey) ++
        "\",\"allowed_ips\":\"" ++ json_escape(Allowed) ++
        "\",\"name\":\"" ++ json_escape(Name) ++ "\"}".

json_escape(S) ->
    lists:flatmap(
      fun($") -> "\\\"";
         ($\\) -> "\\\\";
         ($\n) -> "\\n";
         ($\r) -> "\\r";
         ($\t) -> "\\t";
         (C) -> [C]
      end, S).

base() ->
    trim_trailing_slash(getenv("SVP_AGENT_URL", "http://127.0.0.1:8787")).

request(Method, Path, Auth, Payload) ->
    Token = getenv("SVP_AGENT_TOKEN", ""),
    case Auth andalso Token =:= "" of
        true ->
            io:format(standard_error,
                      "error: SVP_AGENT_TOKEN is not set "
                      "(required for this command)~n", []),
            2;
        false ->
            Headers = [{"accept", "application/json"}] ++
                case Auth of
                    true -> [{"authorization", "Bearer " ++ Token}];
                    false -> []
                end,
            Url = base() ++ Path,
            Req = case Payload of
                      none -> {Url, Headers};
                      _ -> {Url, Headers, "application/json", Payload}
                  end,
            HttpOpts = [{timeout, 15000}, {connect_timeout, 15000}] ++
                ssl_opts(),
            case httpc:request(Method, Req, HttpOpts,
                               [{body_format, binary}]) of
                {ok, {{_Version, Code, _Reason}, _RespHeaders, Body}} ->
                    Shown = string:trim(binary_to_list(Body), trailing, "\n"),
                    case Code >= 200 andalso Code < 300 of
                        true ->
                            case Shown of
                                "" -> ok;
                                _ -> io:format("~s~n", [Shown])
                            end,
                            0;
                        false ->
                            Clean = hd(string:split(Path, "?")),
                            io:format(standard_error,
                                      "error: ~s ~s -> HTTP ~p~n",
                                      [string:uppercase(atom_to_list(Method)),
                                       Clean, Code]),
                            case Shown of
                                "" -> ok;
                                _ -> io:format(standard_error, "~s~n", [Shown])
                            end,
                            1
                    end;
                {error, Reason} ->
                    io:format(standard_error,
                              "error: cannot reach agent at ~s: ~p~n",
                              [base(), Reason]),
                    1
            end
    end.

%% Verify TLS certificates for https:// URLs (httpc defaults are lax).
ssl_opts() ->
    case string:prefix(base(), "https://") of
        nomatch -> [];
        _ ->
            [{ssl, [{verify, verify_peer},
                    {cacerts, public_key:cacerts_get()},
                    {depth, 3},
                    {customize_hostname_check,
                     [{match_fun,
                       public_key:pkix_verify_hostname_match_fun(https)}]}]}]
    end.

getenv(Name, Default) ->
    case os:getenv(Name) of
        false -> Default;
        "" -> Default;
        Value -> Value
    end.

trim_trailing_slash(Url) ->
    case lists:reverse(Url) of
        [$/ | Rest] -> trim_trailing_slash(lists:reverse(Rest));
        _ -> Url
    end.
