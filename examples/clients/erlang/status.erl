%% Secure VPN Panel - Erlang API client example (health + status check).
%% Stdlib only (inets / httpc). Compile and run:
%%   erlc status.erl
%%   SVP_AGENT_TOKEN=... erl -noshell -s status main -s init stop
-module(status).
-export([main/1]).

main(_Args) ->
    Base = trim_trailing_slash(getenv("SVP_AGENT_URL", "http://127.0.0.1:8787")),
    Token = getenv("SVP_AGENT_TOKEN", ""),
    ok = inets:start(),
    _ = ssl:start(),
    Health = get(Base ++ "/api/health", []),
    Status = get(Base ++ "/api/status", [{"authorization", "Bearer " ++ Token}]),
    case Health andalso Status of
        true -> halt(0);
        false -> halt(1)
    end.

get(Url, Headers) ->
    case httpc:request(get, {Url, Headers}, [{timeout, 15000}], []) of
        {ok, {{_Version, Code, _Reason}, _Headers, Body}} ->
            io:format("~s -> HTTP ~p~n~s~n", [Url, Code, Body]),
            Code =:= 200;
        {error, Reason} ->
            io:format(standard_error, "request failed for ~s: ~p~n", [Url, Reason]),
            false
    end.

getenv(Name, Default) ->
    case os:getenv(Name) of
        false -> Default;
        Value -> Value
    end.

trim_trailing_slash(Url) ->
    case lists:reverse(Url) of
        [$/ | Rest] -> lists:reverse(Rest);
        _ -> Url
    end.
