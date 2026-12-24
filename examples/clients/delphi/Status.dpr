program Status;

{ Secure VPN Panel - complete Delphi / Free Pascal client for the agent API.

  One source, two compilers:
    - Free Pascal (fpc): fphttpclient from fcl-web.
    - Delphi: System.Net.HttpClient (THTTPClient).
  Subcommands: health, status, peers, logs,
    add-peer <pubkey> <allowed-ips> [name], remove-peer <pubkey>,
    sub <token> [plain|clash|singbox], --help.
  Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN
  (Bearer for /api/* except public health; never printed).
  Build: fpc Status.dpr        (or open in Delphi and build)
  Run:   ./Status health
  Exit: 0 ok, 1 request/HTTP failure, 2 usage error. }

{$APPTYPE CONSOLE}
{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF}

uses
  SysUtils,
  Classes
{$IFDEF FPC}
  , fphttpclient
{$ELSE}
  , System.Net.URLClient
  , System.Net.HttpClient
{$ENDIF}
  ;

const
  Usage =
    'Usage: Status <command> [args]' + sLineBreak +
    '  health | status | peers | logs' + sLineBreak +
    '  add-peer <pubkey> <allowed-ips> [name]' + sLineBreak +
    '  remove-peer <pubkey>' + sLineBreak +
    '  sub <token> [plain|clash|singbox]' + sLineBreak +
    '  --help' + sLineBreak +
    'Env: SVP_AGENT_URL (default http://127.0.0.1:8787), SVP_AGENT_TOKEN';

var
  Base, Token: string;

function UrlEncode(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if ((C >= 'A') and (C <= 'Z')) or ((C >= 'a') and (C <= 'z')) or
       ((C >= '0') and (C <= '9')) or (C = '-') or (C = '_') or
       (C = '.') or (C = '~') then
      Result := Result + C
    else
      Result := Result + '%' + IntToHex(Ord(C), 2);
  end;
end;

function JsonEscape(const S: string): string;
var
  I: Integer;
  C: Char;
begin
  Result := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    case C of
      '"': Result := Result + '\"';
      '\': Result := Result + '\\';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      #9:  Result := Result + '\t';
    else
      if Ord(C) < 32 then
        Result := Result + '\u' + IntToHex(Ord(C), 4)
      else
        Result := Result + C;
    end;
  end;
end;

{ One request. Auth=True requires Token. Payload='' sends no body.
  Returns the exit code and prints the body (or the error). }
function Request(const Method, Path: string; Auth: Boolean;
  const Payload: string): Integer;
var
  Code: Integer;
  Body: string;
{$IFDEF FPC}
  Client: TFPHTTPClient;
  ReqStream, RespStream: TStringStream;
{$ELSE}
  Client: THTTPClient;
  Response: IHTTPResponse;
  Headers: TNetHeaders;
  ReqStream, RespStream: TStringStream;
{$ENDIF}
begin
  if Auth and (Token = '') then
  begin
    WriteLn(ErrOutput,
      'error: SVP_AGENT_TOKEN is not set (required for this command)');
    Exit(2);
  end;
  Code := 0;
  Body := '';
{$IFDEF FPC}
  Client := TFPHTTPClient.Create(nil);
  RespStream := TStringStream.Create('');
  ReqStream := nil;
  try
    Client.IOTimeout := 15000;
    Client.AddHeader('Accept', 'application/json');
    if Auth then
      Client.AddHeader('Authorization', 'Bearer ' + Token);
    if Payload <> '' then
    begin
      ReqStream := TStringStream.Create(Payload);
      Client.RequestBody := ReqStream;
      Client.AddHeader('Content-Type', 'application/json');
    end;
    try
      { Allow the codes we report ourselves instead of raising. }
      Client.HTTPMethod(Method, Base + Path, RespStream,
        [200, 201, 204, 400, 401, 403, 404, 429, 500]);
      Code := Client.ResponseStatusCode;
      Body := RespStream.DataString;
    except
      on E: Exception do
        Body := E.Message;
    end;
  finally
    ReqStream.Free;
    RespStream.Free;
    Client.Free;
  end;
{$ELSE}
  Client := THTTPClient.Create;
  RespStream := TStringStream.Create('');
  ReqStream := nil;
  try
    Client.ConnectionTimeout := 15000;
    Client.ResponseTimeout := 15000;
    Headers := [TNetHeader.Create('Accept', 'application/json')];
    if Auth then
      Headers := Headers +
        [TNetHeader.Create('Authorization', 'Bearer ' + Token)];
    if Payload <> '' then
    begin
      ReqStream := TStringStream.Create(Payload);
      Headers := Headers +
        [TNetHeader.Create('Content-Type', 'application/json')];
    end;
    try
      if Method = 'GET' then
        Response := Client.Get(Base + Path, RespStream, Headers)
      else if Method = 'POST' then
        Response := Client.Post(Base + Path, ReqStream, RespStream, Headers)
      else if Method = 'DELETE' then
        Response := Client.Delete(Base + Path, RespStream, Headers)
      else
        raise Exception.Create('unsupported method ' + Method);
      Code := Response.StatusCode;
      Body := RespStream.DataString;
    except
      on E: Exception do
        Body := E.Message;
    end;
  finally
    ReqStream.Free;
    RespStream.Free;
    Client.Free;
  end;
{$ENDIF}
  if Code = 0 then
  begin
    WriteLn(ErrOutput, 'error: cannot reach agent at ', Base, ': ', Body);
    Exit(1);
  end;
  while (Body <> '') and (Body[Length(Body)] = #10) do
    Delete(Body, Length(Body), 1);
  if (Code >= 200) and (Code < 300) then
  begin
    if Body <> '' then
      WriteLn(Body);
    Result := 0;
  end
  else
  begin
    WriteLn(ErrOutput, 'error: ', Method, ' ',
      Copy(Path, 1, Pos('?', Path + '?') - 1), ' -> HTTP ', Code);
    if Body <> '' then
      WriteLn(ErrOutput, Body);
    Result := 1;
  end;
end;

var
  Cmd, Payload, Fmt: string;
  Code: Integer;
begin
  if (ParamCount < 1) or (ParamStr(1) = '-h') or
     (ParamStr(1) = '--help') or (ParamStr(1) = 'help') then
  begin
    WriteLn(Usage);
    if ParamCount < 1 then
      Halt(2)
    else
      Halt(0);
  end;
  Base := GetEnvironmentVariable('SVP_AGENT_URL');
  if Base = '' then
    Base := 'http://127.0.0.1:8787';
  while (Base <> '') and (Base[Length(Base)] = '/') do
    Delete(Base, Length(Base), 1);
  Token := GetEnvironmentVariable('SVP_AGENT_TOKEN');
  Cmd := ParamStr(1);
  Code := -1;
  if (Cmd = 'health') and (ParamCount = 1) then
    Code := Request('GET', '/api/health', False, '')
  else if ((Cmd = 'status') or (Cmd = 'peers') or (Cmd = 'logs')) and
          (ParamCount = 1) then
    Code := Request('GET', '/api/' + Cmd, True, '')
  else if (Cmd = 'add-peer') and ((ParamCount = 3) or (ParamCount = 4)) then
  begin
    Payload := '{"public_key":"' + JsonEscape(ParamStr(2)) +
      '","allowed_ips":"' + JsonEscape(ParamStr(3)) + '"';
    if ParamCount = 4 then
      Payload := Payload + ',"name":"' + JsonEscape(ParamStr(4)) + '"';
    Payload := Payload + '}';
    Code := Request('POST', '/api/peers', True, Payload);
  end
  else if (Cmd = 'remove-peer') and (ParamCount = 2) then
    Code := Request('DELETE', '/api/peers/' + UrlEncode(ParamStr(2)),
      True, '')
  else if (Cmd = 'sub') and ((ParamCount = 2) or (ParamCount = 3)) then
  begin
    if ParamCount = 3 then
      Fmt := ParamStr(3)
    else
      Fmt := 'plain';
    if (Fmt <> 'plain') and (Fmt <> 'clash') and (Fmt <> 'singbox') then
    begin
      WriteLn(ErrOutput, 'error: format must be plain, clash or singbox');
      Halt(2);
    end;
    Code := Request('GET',
      '/sub/' + UrlEncode(ParamStr(2)) + '?format=' + Fmt, False, '');
  end;
  if Code < 0 then
  begin
    WriteLn(ErrOutput, Usage);
    Halt(2);
  end;
  Halt(Code);
end.
