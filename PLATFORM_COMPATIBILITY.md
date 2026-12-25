# LingoFuse-pasAgent — 平台与兼容性

## 定位

Pascal 客户端与原生工具提供者仓库；智能体运行时由 Z-AgentHub 提供，本仓库不包含 Python LLM/Agent 服务。

## 已验证环境

| 项目 | 环境 | 级别 |
| --- | --- | --- |
| 编译与运行 | Windows x64 + Lazarus / FPC（lazbuild） | L1：已构建并通过真实服务探针 |
| 协议互通 | 与其他语言共用 `ipc:z_agenthub` 契约 | L1 |
| 其他平台 | Linux / macOS 未在本仓库实测 | L3：仅源码可移植，不作保证 |

## 依赖

- Lazarus / Free Pascal
- LingoFuse 原生动态库（随平台提供）
- 仓库内置的 `zNetV2/` 完整库源码（`Z.Json` 等基础单元，无需子模块）
- 正在运行的 Z-AgentHub LingoFuse 服务端

## 验证命令

```powershell
lazbuild src\pasagent_hub_probe.lpi
.\src\pasagent_hub_probe.exe
```

成功标准：探针输出 `roundtrip=true`、`health_ok=true`，并完成会话创建、读取、列出与删除。