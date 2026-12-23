program pasagent_hub_probe;

{$mode objfpc}{$H+}
{$CODEPAGE UTF8}

{
  Pascal cross-language interoperability probe for Z-AgentHub.

  Prints one compact JSON object on stdout. Diagnostics go to stderr.
}

uses
  SysUtils,
  Z.Json,
  pasagent_hub_client;

type
  TOptions = record
    Endpoint: string;
    AppName: string;
    Token: string;
    SessionId: string;
    Title: string;
    Chat: string;
    TimeoutMs: integer;
    KeepSession: boolean;
  end;

procedure PrintUsage;
begin
  WriteLn(StdErr,
    'Usage: pasagent_hub_probe [--endpoint ADDR] [--app APP] [--token TOKEN]');
  WriteLn(StdErr,
    '  [--timeout MS] [--session ID] [--title TEXT] [--keep-session] [--chat MESSAGE]');
end;

function EnvOr(const Name, DefaultValue: string): string;
begin
  Result := GetEnvironmentVariable(Name);
  if Result = '' then
    Result := DefaultValue;
end;

function ParseArgs: TOptions;
var
  i: integer;
  arg: string;
  function NextValue: string;
  begin
    if i + 1 > ParamCount then
      raise EHubClient.Create('missing value for ' + arg);
    Inc(i);
    Result := ParamStr(i);
  end;
begin
  Result.Endpoint := EnvOr('Z_AGENTHUB_ENDPOINT', 'ipc:z_agenthub');
  Result.AppName := EnvOr('Z_AGENTHUB_APP', 'ZAgentHub');
  Result.Token := EnvOr('Z_AGENTHUB_TOKEN', '');
  Result.SessionId := EnvOr('Z_AGENTHUB_SESSION', '');
  Result.Title := 'pascal-agent probe';
  Result.Chat := '';
  Result.TimeoutMs := 10000;
  Result.KeepSession := False;

  i := 1;
  while i <= ParamCount do
  begin
    arg := ParamStr(i);
    if arg = '--endpoint' then
      Result.Endpoint := NextValue
    else if arg = '--app' then
      Result.AppName := NextValue
    else if arg = '--token' then
      Result.Token := NextValue
    else if arg = '--timeout' then
      Result.TimeoutMs := StrToIntDef(NextValue, 10000)
    else if arg = '--session' then
      Result.SessionId := NextValue
    else if arg = '--title' then
      Result.Title := NextValue
    else if arg = '--chat' then
      Result.Chat := NextValue
    else if arg = '--keep-session' then
      Result.KeepSession := True
    else if (arg = '--help') or (arg = '-h') then
    begin
      PrintUsage;
      Halt(0);
    end
    else
      raise EHubClient.Create('unknown argument: ' + arg);
    Inc(i);
  end;
end;

function ToolCount(const ToolsData: TZ_JsonObject): integer;
begin
  Result := 0;
  if (ToolsData <> nil) and ToolsData.Exists('tools') then
    Result := ToolsData.A['tools'].Count;
end;

function ListContainsSession(const ListData: TZ_JsonObject;
  const SessionId: string): boolean;
var
  arr: TZ_JsonArray;
  i: integer;
begin
  Result := False;
  if (ListData = nil) or (not ListData.Exists('sessions')) then
    Exit;
  arr := ListData.A['sessions'];
  for i := 0 to arr.Count - 1 do
  begin
    if arr.O[i].S['id'] = SessionId then
      Exit(True);
  end;
end;

procedure RunProbe;
var
  opts: TOptions;
  client: TZAgentHubClient;
  req, infoResp, healthResp, manifestResp, toolsResp: TZ_JsonObject;
  createResp, getResp, listResp, deleteResp, chatResp: TZ_JsonObject;
  err, sessionId, taskId, answer: string;
  createdHere: boolean;
  dataObj, sessionObj, taskObj, resultObj: TZ_JsonObject;
  listData, toolsData: TZ_JsonObject;
  outObj: TZ_JsonObject;
  apisCount, toolsCount, listCount: integer;
  healthOk, listContains, chatOk: boolean;
begin
  opts := ParseArgs;
  client := TZAgentHubClient.Create(
    opts.Endpoint, opts.AppName, opts.TimeoutMs, opts.Token);
  infoResp := nil;
  healthResp := nil;
  manifestResp := nil;
  toolsResp := nil;
  createResp := nil;
  getResp := nil;
  listResp := nil;
  deleteResp := nil;
  chatResp := nil;
  createdHere := False;
  try
    if not client.Connect(err) then
      raise EHubClient.Create(err);

    req := BuildRequest('');
    try
      if not client.CallRaw('service_info', req, infoResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(infoResp, err) then
      raise EHubClient.Create(err);

    req := BuildRequest('');
    try
      if not client.CallRaw('health', req, healthResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(healthResp, err) then
      raise EHubClient.Create(err);
    dataObj := EnvelopeData(healthResp);
    healthOk := dataObj.B['ok'];

    req := BuildRequest('');
    try
      if not client.CallRaw('manifest', req, manifestResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(manifestResp, err) then
      raise EHubClient.Create(err);

    req := BuildRequest('');
    try
      if not client.CallRaw('tools', req, toolsResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(toolsResp, err) then
      raise EHubClient.Create(err);
    toolsData := EnvelopeData(toolsResp);
    toolsCount := ToolCount(toolsData);

    sessionId := opts.SessionId;
    if sessionId = '' then
    begin
      req := BuildRequest('');
      try
        req.S['title'] := opts.Title;
        req.S['agent'] := 'default';
        if not client.CallRaw('create_session', req, createResp, err) then
          raise EHubClient.Create(err);
      finally
        req.Free;
      end;
      if not EnvelopeOk(createResp, err) then
        raise EHubClient.Create(err);
      sessionObj := EnvelopeData(createResp).O['session'];
      sessionId := sessionObj.S['id'];
      createdHere := True;
    end;
    if sessionId = '' then
      raise EHubClient.Create('no session id available');

    req := BuildRequest('');
    try
      req.S['session_id'] := sessionId;
      if not client.CallRaw('get_session', req, getResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(getResp, err) then
      raise EHubClient.Create(err);
    sessionObj := EnvelopeData(getResp).O['session'];

    req := BuildRequest('');
    try
      req.I['limit'] := 100;
      if not client.CallRaw('list_sessions', req, listResp, err) then
        raise EHubClient.Create(err);
    finally
      req.Free;
    end;
    if not EnvelopeOk(listResp, err) then
      raise EHubClient.Create(err);
    listData := EnvelopeData(listResp);
    listCount := listData.I['count'];
    listContains := ListContainsSession(listData, sessionId);

    apisCount := 0;
    if infoResp.Exists('apis') then
      apisCount := infoResp.A['apis'].Count;

    outObj := TZ_JsonObject.Create;
    try
      outObj.S['language'] := 'pascal';
      outObj.S['client'] := 'LingoFuse-pasAgent';
      outObj.S['endpoint'] := opts.Endpoint;
      outObj.S['app'] := opts.AppName;
      outObj.S['service'] := infoResp.S['name'];
      outObj.S['version'] := infoResp.S['version'];
      outObj.S['app_name'] := infoResp.S['app_name'];
      outObj.I['apis_count'] := apisCount;
      outObj.B['health_ok'] := healthOk;
      outObj.S['manifest_kind'] := EnvelopeData(manifestResp).S['kind'];
      outObj.I['tools_count'] := toolsCount;
      outObj.S['session_id'] := sessionId;
      outObj.S['session_title'] := sessionObj.S['title'];
      outObj.B['session_ok'] := sessionObj.S['id'] = sessionId;
      outObj.I['list_count'] := listCount;
      outObj.B['list_contains_session'] := listContains;
      outObj.B['roundtrip'] := True;

      if opts.Chat <> '' then
      begin
        chatOk := False;
        try
          req := BuildRequest('');
          try
            req.S['message'] := opts.Chat;
            req.S['session_id'] := sessionId;
            req.B['wait'] := True;
            if not client.CallRaw('chat', req, chatResp, err) then
              raise EHubClient.Create(err);
          finally
            req.Free;
          end;
          if EnvelopeOk(chatResp, err) then
          begin
            dataObj := EnvelopeData(chatResp);
            taskId := dataObj.S['task_id'];
            answer := '';
            if dataObj.Exists('task') then
            begin
              taskObj := dataObj.O['task'];
              if taskId = '' then
                taskId := taskObj.S['id'];
              if taskObj.Exists('result') then
              begin
                resultObj := taskObj.O['result'];
                if resultObj.Exists('answer') then
                  answer := resultObj.S['answer'];
              end;
              if (answer = '') and taskObj.Exists('answer') then
                answer := taskObj.S['answer'];
            end;
            outObj.B['chat_ok'] := True;
            outObj.S['chat_task_id'] := taskId;
            outObj.S['chat_answer'] := answer;
            chatOk := True;
          end;
        except
          on E: Exception do
            outObj.S['chat_error'] := E.Message;
        end;
        if not chatOk then
        begin
          if not outObj.Exists('chat_ok') then
            outObj.B['chat_ok'] := False;
          if not outObj.Exists('chat_error') then
            outObj.S['chat_error'] := err;
        end;
      end;

      if createdHere and (not opts.KeepSession) then
      begin
        req := BuildRequest('');
        try
          req.S['session_id'] := sessionId;
          if not client.CallRaw('delete_session', req, deleteResp, err) then
            raise EHubClient.Create(err);
        finally
          req.Free;
        end;
        if not EnvelopeOk(deleteResp, err) then
          raise EHubClient.Create(err);
        outObj.B['session_deleted'] := True;
      end;

      WriteLn(outObj.ToJSONString(False).Text);
    finally
      outObj.Free;
    end;
  finally
    FreeJsonObject(chatResp);
    FreeJsonObject(deleteResp);
    FreeJsonObject(listResp);
    FreeJsonObject(getResp);
    FreeJsonObject(createResp);
    FreeJsonObject(toolsResp);
    FreeJsonObject(manifestResp);
    FreeJsonObject(healthResp);
    FreeJsonObject(infoResp);
    client.Free;
  end;
end;

begin
  try
    RunProbe;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, '[pascal-agent probe] ERROR: ' + E.Message);
      Halt(1);
    end;
  end;
end.