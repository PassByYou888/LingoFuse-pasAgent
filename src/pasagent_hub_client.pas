unit pasagent_hub_client;

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

{
  Pascal client for the unified Z-AgentHub LingoFuse protocol.

  Default endpoint: ipc:z_agenthub
  Target app:       ZAgentHub
  Wire format:      LingoFuse JSON Call
}

interface

uses
  SysUtils,
  Classes,
  lingofuse_import,
  Z.Json;

type
  EHubClient = class(Exception);

  TZAgentHubClient = class
  private
    FEndpoint: string;
    FAppName: string;
    FToken: string;
    FTimeout: integer;
    FConnected: boolean;
    FPrepared: boolean;
    function CallAPI(const APIName: string; Request: TZ_JsonObject;
      out ResponseBytes: TBytes; out AError: string): boolean;
  public
    constructor Create(const AEndpoint: string = 'ipc:z_agenthub';
      const AAppName: string = 'ZAgentHub'; ATimeout: integer = 10000;
      const AToken: string = '');
    destructor Destroy; override;
    function Connect(out AError: string): boolean;
    procedure Disconnect;
    function CallRaw(const APIName: string; Request: TZ_JsonObject;
      out Response: TZ_JsonObject; out AError: string): boolean;
    property Endpoint: string read FEndpoint;
    property AppName: string read FAppName;
    property Timeout: integer read FTimeout;
    property Connected: boolean read FConnected;
  end;

function NewJsonObject: TZ_JsonObject;
procedure FreeJsonObject(var Obj: TZ_JsonObject);

{ Build one request object and attach the optional auth token. }
function BuildRequest(const AToken: string = ''): TZ_JsonObject;

{ Return True when the response envelope is successful. }
function EnvelopeOk(Response: TZ_JsonObject; out AError: string): boolean;

{ Return the envelope "data" object when present, otherwise the response itself. }
function EnvelopeData(Response: TZ_JsonObject): TZ_JsonObject;

implementation

function NewJsonObject: TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
end;

procedure FreeJsonObject(var Obj: TZ_JsonObject);
begin
  if Obj <> nil then
    FreeAndNil(Obj);
end;

function BuildRequest(const AToken: string): TZ_JsonObject;
begin
  Result := TZ_JsonObject.Create;
  if AToken <> '' then
    Result.S['token'] := AToken;
end;

function EnvelopeOk(Response: TZ_JsonObject; out AError: string): boolean;
begin
  AError := '';
  if Response = nil then
  begin
    AError := 'empty response object';
    Exit(False);
  end;
  if Response.Exists('ok') and (not Response.B['ok']) then
  begin
    if Response.Exists('error') then
      AError := Response.S['error']
    else
      AError := 'request failed';
    Exit(False);
  end;
  Result := True;
end;

function EnvelopeData(Response: TZ_JsonObject): TZ_JsonObject;
begin
  if (Response <> nil) and Response.Exists('data') then
    Result := Response.O['data']
  else
    Result := Response;
end;

constructor TZAgentHubClient.Create(const AEndpoint, AAppName: string;
  ATimeout: integer; const AToken: string);
begin
  inherited Create;
  if Trim(AEndpoint) = '' then
    FEndpoint := 'ipc:z_agenthub'
  else
    FEndpoint := Trim(AEndpoint);
  if Trim(AAppName) = '' then
    FAppName := 'ZAgentHub'
  else
    FAppName := Trim(AAppName);
  if ATimeout <= 0 then
    FTimeout := 10000
  else
    FTimeout := ATimeout;
  FToken := AToken;
  FConnected := False;
  FPrepared := False;
end;

destructor TZAgentHubClient.Destroy;
begin
  Disconnect;
  inherited Destroy;
end;

function TZAgentHubClient.Connect(out AError: string): boolean;
begin
  Result := False;
  AError := '';
  if FConnected then
    Exit(True);
  try
    LF_SetOptionEx('ConsoleOutput', 'False');
    LF_ResetPrepare;
    LF_SetOptionEx('Wait_Connection_ReadyOk', 'True');
    LF_SetOptionEx('Overlap_Connection', 'True');
    if LF_PrepareClientEx(FEndpoint, nil) = -1 then
    begin
      AError := 'LF_PrepareClientEx failed for endpoint ' + FEndpoint;
      Exit(False);
    end;
    FPrepared := True;
    if LF_PrepareDone() <> 1 then
    begin
      AError := 'LF_PrepareDone failed for endpoint ' + FEndpoint;
      Disconnect;
      Exit(False);
    end;
    FConnected := True;
    Result := True;
  except
    on E: Exception do
    begin
      AError := 'Connect failed: ' + E.Message;
      Disconnect;
      Result := False;
    end;
  end;
end;

procedure TZAgentHubClient.Disconnect;
begin
  if FPrepared then
  begin
    try
      LF_ExitMainThread;
    except
    end;
    try
      LF_Shutdown;
    except
    end;
    FPrepared := False;
  end;
  FConnected := False;
end;

function TZAgentHubClient.CallAPI(const APIName: string;
  Request: TZ_JsonObject; out ResponseBytes: TBytes;
  out AError: string): boolean;
var
  hnd, res: TDataHnd;
  req: TZ_JsonObject;
begin
  Result := False;
  AError := '';
  SetLength(ResponseBytes, 0);

  if not FConnected then
  begin
    if not Connect(AError) then
      Exit(False);
  end;

  if Request = nil then
    req := BuildRequest(FToken)
  else
  begin
    req := TZ_JsonObject.Create;
    try
      req.Assign(Request);
      if (FToken <> '') and (not req.Exists('token')) then
        req.S['token'] := FToken;
    except
      req.Free;
      raise;
    end;
  end;

  try
    hnd := LF_CreateDataEx(APIName);
    if hnd = nil then
    begin
      AError := 'LF_CreateDataEx returned nil for API "' + APIName + '"';
      Exit(False);
    end;
    try
      if not LF_WriteStringBytes(hnd, req.ToBytes) then
      begin
        AError := 'Failed to write request bytes for API "' + APIName + '"';
        Exit(False);
      end;

      res := LF_CallEx(FAppName, hnd, uint64(FTimeout));
      if res = nil then
      begin
        AError := 'LF_CallEx returned nil for API "' + APIName +
          '" (timeout or network error)';
        Exit(False);
      end;
      try
        if LF_GetSize(res) <= 0 then
        begin
          AError := 'Empty response from API "' + APIName + '"';
          Exit(False);
        end;
        if not LF_ReadStringBytes(res, ResponseBytes) then
        begin
          AError := 'Failed to read response bytes for API "' + APIName + '"';
          Exit(False);
        end;
        if Length(ResponseBytes) = 0 then
        begin
          AError := 'Empty response payload from API "' + APIName + '"';
          Exit(False);
        end;
        Result := True;
      finally
        LF_FreeData(res);
      end;
    finally
      LF_FreeData(hnd);
    end;
  finally
    req.Free;
  end;
end;

function TZAgentHubClient.CallRaw(const APIName: string;
  Request: TZ_JsonObject; out Response: TZ_JsonObject;
  out AError: string): boolean;
var
  bytes: TBytes;
begin
  Result := False;
  Response := nil;
  AError := '';
  if not CallAPI(APIName, Request, bytes, AError) then
    Exit(False);
  Response := TZ_JsonObject.Create;
  if not Response.Parae(bytes) then
  begin
    AError := 'API "' + APIName + '" returned invalid JSON';
    FreeAndNil(Response);
    Exit(False);
  end;
  Result := True;
end;

end.