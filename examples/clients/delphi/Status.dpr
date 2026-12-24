program Status;

{ Secure VPN Panel - Delphi / Free Pascal API client example.

  Calls GET /api/health and the authenticated GET /api/status on the
  agent. One source, two compilers:
    - Free Pascal (fpc): uses fphttpclient from fcl-web.
    - Delphi: uses System.Net.HttpClient (THTTPClient).
  Usage:
    SVP_AGENT_URL=https://vpn.example.com SVP_AGENT_TOKEN=<token> ./Status }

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

{ GET Base + Path; sends the Bearer header when Token is non-empty.
  Returns the body and sets Code to the HTTP status (0 on transport
  error, with the error message in the result). }
function Fetch(const Base, Path, Token: string; out Code: Integer): string;
{$IFDEF FPC}
var
  Client: TFPHTTPClient;
  Stream: TStringStream;
begin
  Code := 0;
  Result := '';
  Client := TFPHTTPClient.Create(nil);
  Stream := TStringStream.Create('');
  try
    Client.IOTimeout := 15000;
    if Token <> '' then
      Client.AddHeader('Authorization', 'Bearer ' + Token);
    try
      { Allow the error codes we want to print instead of raising. }
      Client.HTTPMethod('GET', Base + Path, Stream, [200, 401, 403, 404, 500]);
      Code := Client.ResponseStatusCode;
      Result := Stream.DataString;
    except
      on E: Exception do
        Result := E.Message;
    end;
  finally
    Stream.Free;
    Client.Free;
  end;
end;
{$ELSE}
var
  Client: THTTPClient;
  Response: IHTTPResponse;
  Headers: TNetHeaders;
begin
  Code := 0;
  Result := '';
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 15000;
    Client.ResponseTimeout := 15000;
    if Token <> '' then
      Headers := [TNetHeader.Create('Authorization', 'Bearer ' + Token)]
    else
      Headers := [];
    try
      Response := Client.Get(Base + Path, nil, Headers);
      Code := Response.StatusCode;
      Result := Response.ContentAsString;
    except
      on E: Exception do
        Result := E.Message;
    end;
  finally
    Client.Free;
  end;
end;
{$ENDIF}

var
  Base, Token, Body: string;
  Code: Integer;
begin
  Base := GetEnvironmentVariable('SVP_AGENT_URL');
  if Base = '' then
    Base := 'http://127.0.0.1:8787';
  while (Base <> '') and (Base[Length(Base)] = '/') do
    Delete(Base, Length(Base), 1);
  Token := GetEnvironmentVariable('SVP_AGENT_TOKEN');

  Body := Fetch(Base, '/api/health', '', Code);
  if Code = 0 then
  begin
    WriteLn(ErrOutput, 'unreachable: ', Body);
    Halt(1);
  end;
  WriteLn('health HTTP ', Code, ': ', Body);

  if Token = '' then
  begin
    WriteLn(ErrOutput, 'SVP_AGENT_TOKEN is not set; skipping /api/status.');
    Halt(2);
  end;

  Body := Fetch(Base, '/api/status', Token, Code);
  if Code = 0 then
  begin
    WriteLn(ErrOutput, 'unreachable: ', Body);
    Halt(1);
  end;
  WriteLn('status HTTP ', Code, ': ', Body);
  if Code <> 200 then
    Halt(1);
end.
