# pasAgent — Z-AgentHub 的 Pascal 客户端（v1 线）

> **Z 系开源项目导航**：本项目属于 Z 系开源生态。项目入口 [github.com/PassByYou888/Z-AgentHub](https://github.com/PassByYou888/Z-AgentHub) · 能力与下载总览 [zpascal.net](https://zpascal.net/) · 桌面工作台 [Z-Studio](https://zpascal.net/zstudio.html) · 开源主页 [GitHub @PassByYou888](https://github.com/PassByYou888) · 问题反馈 [Issues](https://github.com/PassByYou888/LingoFuse-pasAgent/issues)

> 中文版：[readme.md](readme.md) | English version: [readme_en.md](readme_en.md)

> **开发理念：以人类为中心，借助 AI 的力量。** 离开 AI 之后，人类仍然可以依靠源码、文档和常规工程流程接手并继续开发。

**LingoFuse-pasAgent 是 Z-AgentHub 的 Pascal 官方客户端与工具提供者仓库（v1 线），已移除自建 Python LLM/Agent 服务体系。**

旧的 `llm_service.py`、`llm_proxy.py`、`mcp_api_tool.py`、`language_middleware.py` 与 Python 绑定副本不再随仓库发布。所有模型调用、多模态、结构化输出、会话、任务编排和 MCP 能力统一连接 [Z-AgentHub](https://github.com/PassByYou888/Z-AgentHub)。

---

<!-- z-agenthub-language-fit-start -->

## Pascal v1：老桌面工具不必重写，也能接上 Agent

工厂、诊所和内部团队里，仍有很多 Pascal 工具直接连着串口设备、本地数据库和打印报表。让它们改用另一门语言重写不现实；让 Agent 通过这套已经可信的代码接入，则完全可行。

### v1 客户端让 Pascal 团队能做什么

- 窗体、事件处理和设备代码继续留在 Pascal；把选定动作暴露成原生 LingoFuse 工具，而不是重写应用。
- 在现有 v1 代码里用 TZAgentHubClient 向 Z-AgentHub 要报表、表单更新或数据库检查，再把结果写回 Pascal。
- 与 C++、C#、TypeScript、Pascal v3 客户端共享会话，让新的 Web 控制台能和老桌面工具协同。

### 老 Pascal 工具为什么难接

- 多年的事件驱动窗体代码和冗长样板，让每次新集成都比预想多改很多文件。
- Delphi 与 Free Pascal 方言差异，加上分散的 JSON、HTTP 库，生成的片段经常编不过。
- 设备和数据库逻辑是有价值、经受过考验的部分，为了接 LLM 把它换掉，等于扔掉最可靠的部分。

### 存量任务：重写风险与 v1 Agent 路径

| 存量任务 | 重写风险 | Pascal v1 路径 |
| --- | --- | --- |
| 读取设备状态 | 替换能用的串口代码 | 把现有例程暴露成工具 |
| 更新窗体 | 在另一套栈里重做 UI | Pascal 应用 Agent 结果 |
| 打印报表 | 先把数据搬到 Web | 原生报表工具保留 |

### Agent 规划，Pascal 仍然掌控执行

```mermaid
flowchart TD
    Operator["操作员说出需求"] --> Hub["Z-AgentHub 规划"]
    Hub -->|"LingoFuse JSON"| Client["TZAgentHubClient"]
    Client --> Tool["Pascal v1 工具提供者"]
    Tool --> Device["串口 / 数据库 / 报表"]
    Device --> Form["VCL 或 LCL 窗体更新"]
    Form --> Operator
    Hub --> Shared["与其他客户端共享会话"]
```

规划、模型和共享会话归 Z-AgentHub；本 v1 仓库保留原生 Pascal 边界和工具提供者路径。v3 是新的示例线，v1 继续服务现有桌面代码。

---

## 架构

```mermaid
flowchart LR
    subgraph CLIENT["Pascal 侧（本仓库）"]
        APP["Pascal 应用 / 业务代码"]
        SDK["TZAgentHubClient<br/>pasagent_hub_client.pas"]
        TOOL["原生工具提供者<br/>pascal_agent_api / pascal_agent_service / CreateHealthCheck"]
    end
    subgraph LF["LingoFuse"]
        EP["ipc:z_agenthub"]
        APP2["ZAgentHub"]
    end
    subgraph HUB["Z-AgentHub 服务端"]
        RT["HubRuntime"]
        CAP["模型网关 / 多模态 / 会话 / 编排 / MCP"]
    end
    APP --> SDK --> EP --> APP2 --> RT
    TOOL --> EP
    RT --> CAP
```

| 层 | 职责 |
| --- | --- |
| Z-AgentHub | 智能体主循环、模型 Provider、多模态、结构化输出、会话、任务编排、MCP、鉴权与审计 |
| LingoFuse | 跨语言 IPC 传输、JSON Call 与统一错误信封 |
| 本仓库 | Pascal 客户端库、互通探针与原生工具提供者 |

---

## 统一协议

- 默认端点：`ipc:z_agenthub`
- 目标应用：`ZAgentHub`
- 传输：LingoFuse JSON Call
- 成功信封：`{"ok":true,"status":200,"data":{...}}`
- 失败信封：`{"ok":false,"status":<code>,"error":"...","data":{...}}`
- 鉴权：请求 JSON 增加 `token` 字段；服务端启用鉴权时需要
- 默认能力：22 个 JSON API，覆盖发现、会话、任务与编排

`service_info` 直接返回服务信息；其余接口返回统一信封。`TZAgentHubClient.CallRaw` 支持全部 22 个 API，`EnvelopeOk` / `EnvelopeData` 用于检查响应并取得 `data` 子对象。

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

## 快速开始

### 1. 启动 Z-AgentHub

按 [Z-AgentHub 客户端接入文档](https://github.com/PassByYou888/Z-AgentHub/blob/main/docs/CLIENT_INTEGRATION.md) 启动服务端，默认监听 `ipc:z_agenthub`。

### 2. 准备环境

- Lazarus / Free Pascal（`lazbuild` 或 IDE）
- `LingoFuse64.dll` / `liblingofuse.so` / `liblingofuse.dylib` 位于 `PATH` 或可执行文件同目录
- 仓库已内置 `zNetV2/` 库源码（提供 `Z.Json` 等公共 Pascal 单元，无需子模块）

### 3. 编译并运行探针

```powershell
lazbuild src\pasagent_hub_probe.lpi
.\src\pasagent_hub_probe.exe
```

探针支持 `--endpoint`、`--app`、`--token`、`--timeout`、`--session`、`--title`、`--keep-session`、`--chat` 参数，以及对应的 `Z_AGENTHUB_*` 环境变量。成功时输出单行 JSON，包含 `service`、`version`、`apis_count`、`health_ok`、`tools_count`、`session_ok`、`roundtrip` 等字段。

---

## 仓库结构

| 路径 | 说明 |
| --- | --- |
| `src/pasagent_hub_client.pas` | Z-AgentHub Pascal 客户端 |
| `src/pasagent_hub_probe.lpr/.lpi` | 统一协议互通探针 |
| `src/pascal_agent_api.lpr/.lpi` | 原生工具提供者示例（加减乘除） |
| `src/pascal_agent_service.lpr/.lpi` | 工具服务信标示例 |
| `src/CreateHealthCheck/` | 原生 LCL 工具提供者示例 |
| `src/lingofuse_*.pas` | LingoFuse Pascal 绑定辅助单元 |
| `zNetV2/` | 内置的 Pascal 基础库完整源码（无需子模块） |

---

## 与其他语言客户端互通

以下仓库使用同一个端点、应用名与 JSON 契约，会话和任务可在同一个 Z-AgentHub 实例中共享：

- [LingoFuse-pasAgent](https://github.com/PassByYou888/LingoFuse-pasAgent)（本仓库，Pascal v1）
- [LingoFuse-pasAgent-v3](https://github.com/PassByYou888/LingoFuse-pasAgent-v3)（Pascal v3）
- [LingoFuse-cppAgent](https://github.com/PassByYou888/LingoFuse-cppAgent)（C++）
- [LingoFuse-csharpAgent](https://github.com/PassByYou888/LingoFuse-csharpAgent)（C#）
- [LingoFuse-tsAgent](https://github.com/PassByYou888/LingoFuse-tsAgent)（TypeScript）

v1 与 v3 的差异仅在仓库历史与附带示例；两者都只做客端侧工作，不再维护 Python LLM 服务。

---

## 边界

- 不包含模型推理、Agent 主循环、Provider 网关、会话存储、任务编排或 MCP 服务端实现。
- `pascal_agent_api`、`pascal_agent_service` 与 `CreateHealthCheck` 是原生工具提供者或示例，不提供 LLM 服务。
- 服务端实时能力以 `manifest` 返回的契约为准。

## 许可证

MIT，见 [LICENSE](LICENSE)。

## 依赖关系与相关项目

- **Z 系关系**：本项目是 LingoFuse / Z-AgentHub 的官方 pas 语言客户端，通过 LingoFuse 统一 JSON 协议与 Z-AgentHub 通信；主项目见 [LingoFuse](https://github.com/PassByYou888/LingoFuse)，平台见 [Z-AgentHub](https://github.com/PassByYou888/Z-AgentHub)。
- **构建与运行依赖**：按本语言生态的构建清单与 Quick Start 安装运行时和包依赖；依赖清单与版本要求以仓库构建文件为准。
- **第三方组件**：语言运行时与包管理器依赖不随本仓库打包，保留各自原许可。

## 授权与法律风险自评清单

> 本清单为工程自评，不构成法律意见，也不构成权利无瑕疵担保；使用或分发前请阅读根 `LICENSE`、`THIRD_PARTY_NOTICES.md` 与 `LICENSES/`。

- **根许可**：MIT（见根目录 `LICENSE`）；第三方组件（如有）保留其原许可。
- **源码再分发**：保留根 `LICENSE`、版权声明、源文件头归属与第三方许可提示；修改第三方文件须保留原声明并注明修改。
- **二进制与模型分发**：随包附带本仓库的许可与第三方声明；若 Release 附件包含第三方库/模型，按上游要求附带其许可全文与归属。
- **商业/闭源分发**：可保留版权与许可声明后使用原创部分；如包含 GPL/LGPL/专有第三方文件，须先逐项核对其义务并替换或取得授权。
- **专利与标准**：如涉及编解码、算法、模型或行业标准，仓库许可不授予专利许可，商业分发前自行做 FTO/专利评估。
- **无担保**：软件按“现状”提供，不附带适销性、特定用途适用性或不侵权担保，使用风险自担。
- **结论**：如不能接受上述任一残余风险，请先替换相关组件、取得授权或停止使用/分发。
