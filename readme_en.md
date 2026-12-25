# pasAgent — Pascal Client for Z-AgentHub (v1 Lineage)

> **Z-series open-source navigation**: this project is part of the Z-series open-source ecosystem. Project entry [github.com/PassByYou888/Z-AgentHub](https://github.com/PassByYou888/Z-AgentHub) · Capability and download overview [zpascal.net](https://zpascal.net/) · Desktop workbench [Z-Studio](https://zpascal.net/zstudio.html) · GitHub [@PassByYou888](https://github.com/PassByYou888) · Feedback [Issues](https://github.com/PassByYou888/LingoFuse-pasAgent/issues)

> Chinese version: [readme.md](readme.md) | English version: [readme_en.md](readme_en.md)

[Chinese](readme.md) | English

> **Development philosophy: human-centered, AI-assisted.** You can take this repository and continue development without AI, using the source code, documentation and standard engineering workflows.

**LingoFuse-pasAgent is the official Pascal client and tool-provider repository for Z-AgentHub (v1 lineage). It no longer ships a self-hosted Python LLM/agent service.**

The old `llm_service.py`, `llm_proxy.py`, `mcp_api_tool.py`, `language_middleware.py` and Python binding copies are no longer published with the repository. All model calls, multimodal input, structured output, sessions, task orchestration and MCP capabilities connect to [Z-AgentHub](https://github.com/PassByYou888/Z-AgentHub).

---

<!-- z-agenthub-language-fit-start -->

## Pascal v1: old desktop tools should not need a rewrite to gain an Agent

Many factories, clinics and internal teams still run Pascal tools that touch serial devices, local databases and printed reports. Rewriting them in another language is unrealistic; giving them an Agent path through the code they already trust is not.

### What the v1 client lets a Pascal team do

- Keep the VCL/LCL form, event handlers and device code in Pascal; expose selected actions as native LingoFuse tools instead of rewriting the application.
- Use TZAgentHubClient from existing v1 code to ask Z-AgentHub for a report, a form update or a database check, then apply the result in Pascal.
- Share sessions with C++, C#, TypeScript and Pascal v3 clients, so a new web console can coordinate work with an old desktop tool.

### Why the old Pascal tool is hard to connect

- Years of event-driven form code and verbose boilerplate make every new integration touch more files than expected.
- Delphi and Free Pascal dialect differences, plus scattered JSON and HTTP libraries, mean generated snippets often fail to compile.
- The device or database logic is valuable and tested; replacing it just to reach an LLM throws away the reliable part.

### Legacy task: rewrite risk vs. v1 Agent path

| Legacy task | Rewrite risk | Pascal v1 path |
| --- | --- | --- |
| Read device status | Replace working serial code | Expose existing routine as tool |
| Update a form | Rebuild UI in another stack | Pascal applies Agent result |
| Print a report | Move data to a web app | Native report tool stays |

### Keeping Pascal in charge while the Agent plans

```mermaid
flowchart TD
    Operator["Operator states a request"] --> Hub["Z-AgentHub plans"]
    Hub -->|"LingoFuse JSON"| Client["TZAgentHubClient"]
    Client --> Tool["Pascal v1 tool provider"]
    Tool --> Device["Serial / database / report"]
    Device --> Form["VCL or LCL form update"]
    Form --> Operator
    Hub --> Shared["Shared session with other clients"]
```

Z-AgentHub owns planning, models and shared sessions; this v1 repository keeps the native Pascal boundary and the tool-provider path. v3 is the current example line; v1 remains for existing desktop code.

---

## Architecture

```mermaid
flowchart LR
    subgraph CLIENT["Pascal side (this repository)"]
        APP["Pascal application / business code"]
        SDK["TZAgentHubClient<br/>pasagent_hub_client.pas"]
        TOOL["Native tool providers<br/>pascal_agent_api / pascal_agent_service / CreateHealthCheck"]
    end
    subgraph LF["LingoFuse"]
        EP["ipc:z_agenthub"]
        APP2["ZAgentHub"]
    end
    subgraph HUB["Z-AgentHub server"]
        RT["HubRuntime"]
        CAP["Model gateway / multimodal / sessions / orchestration / MCP"]
    end
    APP --> SDK --> EP --> APP2 --> RT
    TOOL --> EP
    RT --> CAP
```

| Layer | Responsibility |
| --- | --- |
| Z-AgentHub | Agent loop, models, sessions, MCP, auth |
| LingoFuse | IPC transport, JSON Call, error envelope |
| This repository | Pascal client, probe, native tool providers |

---

## Unified protocol

- Default endpoint: `ipc:z_agenthub`
- Target application: `ZAgentHub`
- Transport: LingoFuse JSON Call
- Success envelope: `{"ok":true,"status":200,"data":{...}}`
- Error envelope: `{"ok":false,"status":<code>,"error":"...","data":{...}}`
- Authentication: add a `token` field to the request JSON when the server enables auth
- Default capabilities: 22 JSON APIs covering discovery, sessions, tasks and orchestration

`service_info` returns service information directly; every other API returns the unified envelope. `TZAgentHubClient.CallRaw` supports all 22 APIs, and `EnvelopeOk` / `EnvelopeData` check the response and obtain the `data` sub-object.

```pascal
uses SysUtils, Z.Json, pasagent_hub_client;

var
  Client: TZAgentHubClient;
  Req, Resp: TZ_JsonObject;
  Err: string;
begin
  Client := TZAgentHubClient.Create('ipc:z_agenthub', 'ZAgentHub', 10000, '');
  try
    if not Client.Connect(Err) then
      raise Exception.Create(Err);
    Req := BuildRequest('');
    try
      if not Client.CallRaw('health', Req, Resp, Err) then
        raise Exception.Create(Err);
      try
        WriteLn(EnvelopeData(Resp).B['ok']);
      finally
        Resp.Free;
      end;
    finally
      Req.Free;
    end;
  finally
    Client.Free;
  end;
end;
```

---

## Quick start

### 1. Start Z-AgentHub

Follow the [Z-AgentHub client integration guide](https://github.com/PassByYou888/Z-AgentHub/blob/main/docs/CLIENT_INTEGRATION.md) to start the server. It listens on `ipc:z_agenthub` by default.

### 2. Prepare the environment

- Lazarus / Free Pascal (`lazbuild` or the IDE)
- `LingoFuse64.dll` / `liblingofuse.so` / `liblingofuse.dylib` on `PATH` or beside the executable
- The `zNetV2/` library source is bundled in-repo (it provides shared Pascal units such as `Z.Json`; no submodule needed)

### 3. Build and run the probe

```powershell
lazbuild src\pasagent_hub_probe.lpi
.\src\pasagent_hub_probe.exe
```

The probe supports `--endpoint`, `--app`, `--token`, `--timeout`, `--session`, `--title`, `--keep-session`, `--chat` and the corresponding `Z_AGENTHUB_*` environment variables. On success it prints a single line of JSON containing `service`, `version`, `apis_count`, `health_ok`, `tools_count`, `session_ok`, `roundtrip` and related fields.

---

## Repository layout

- `src/pasagent_hub_client.pas` — Z-AgentHub Pascal client
- `src/pasagent_hub_probe.lpr/.lpi` — Unified-protocol interoperability probe
- `src/pascal_agent_api.lpr/.lpi` — Native tool-provider example
- `src/pascal_agent_service.lpr/.lpi` — Tool-service beacon example
- `src/CreateHealthCheck/` — Native LCL tool-provider example
- `src/lingofuse_*.pas` — LingoFuse Pascal binding helper units
- `zNetV2/` — Bundled complete Pascal foundation library source (no submodule)

---

## Interoperability with other language clients

The following repositories use the same endpoint, application name and JSON contract; sessions and tasks can be shared in the same Z-AgentHub instance:

- [LingoFuse-pasAgent](https://github.com/PassByYou888/LingoFuse-pasAgent) (this repository, Pascal v1)
- [LingoFuse-pasAgent-v3](https://github.com/PassByYou888/LingoFuse-pasAgent-v3) (Pascal v3)
- [LingoFuse-cppAgent](https://github.com/PassByYou888/LingoFuse-cppAgent) (C++)
- [LingoFuse-csharpAgent](https://github.com/PassByYou888/LingoFuse-csharpAgent) (C#)
- [LingoFuse-tsAgent](https://github.com/PassByYou888/LingoFuse-tsAgent) (TypeScript)

The difference between v1 and v3 is repository history and bundled examples; both are client-side only and no longer maintain a Python LLM service.

---

## Boundaries

- This repository contains no model inference, Agent loop, provider gateway, session storage, task orchestration or MCP server implementation.
- `pascal_agent_api`, `pascal_agent_service` and `CreateHealthCheck` are native tool providers or examples; they do not provide an LLM service.
- Live server capabilities are governed by the contract returned by `manifest`.

## License

MIT, see [LICENSE](LICENSE).
