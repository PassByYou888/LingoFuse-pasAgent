# LingoFuse-pasAgent 平台、编译器与兼容性统一规范

> 适用项目：`LingoFuse-pasAgent`（GitHub：`PassByYou888/LingoFuse-pasAgent`）
> 规范版本：Z 系 GitHub 开源项目《平台与编译器兼容性统一规范》v1.0（2026-12-21）
> 整理基线：`main` 分支提交 `83c1ddf`（整理前 HEAD）；证据来自仓库 README、`docs/`、`THIRD_PARTY_NOTICES.md` 与本次文件扫描。

## 1. 规范摘要

- 项目定位：Pascal 智能体运行时（信标服务 + 工具提供者 + LLM 客户端 SDK）
- 实现语言：Object Pascal（Lazarus / FPC 3.2+）；辅以 PowerShell / Python 脚本
- 已验证平台与编译器：见第 3 节（只列仓库有记录者）。
- 源码设计或可移植目标：未声明额外目标。
- 明确不支持或未实测：2 条，见第 4 节。
- 统一结论：Build_Guide 明确适用 Windows 10/11 x64，Lazarus/FPC 3.2+ 经 lazbuild 构建；其他平台未记录。

## 2. 兼容性分级图例

- L1 运行级验证：已在目标 OS/CPU 上编译并实际运行测试、演示或自测通过。
- L2 编译级验证：已在目标 OS/CPU 上编译链接通过，但未运行或仅少量运行。
- L3 源码可用、未记录实测：源码或构建脚本面向该目标，但仓库内没有可核实的构建/运行记录；对外不宣称已支持。
- L4 明确不支持/不适用：编译期拒绝、文档明确不支持或不在项目职责范围。

## 3. 已验证环境

- Windows 10/11 x64：README 记录核心运行时长时间稳定（134 次连续调用、20,000 条 fcalls、14 天级别运行）等功能与稳定性验证。
- 源码构建：Lazarus（含 FPC 3.2+）与 PowerShell 脚本 `init_env.ps1`；预编译包为 Windows x64，运行时需 VC++ 2015-2022 x86/x64 可再发行程序包。

## 4. 源码设计目标、未验证平台与不支持项

源码设计或可移植目标：

- 无。

未验证或明确不支持：

- Linux、macOS、移动端：Build_Guide 未覆盖，仓库没有实测记录。
- 32 位 Windows 宿主：Build_Guide 只写 Windows 10/11 64 位。

## 5. 编译器、语言模式与构建链

- Lazarus 4.x / FPC 3.2+，必须用 `lazbuild` 或 IDE 构建 `.lpi` 项目。
- PowerShell 用于环境初始化与打包；Python 用于部分服务脚本（依 README 的 Python 组件）。

## 6. 运行时与外部依赖

- Windows：LingoFuse64.dll、zIPC 等运行库；VC++ 2015-2022 可再发行程序包。
- LLM 服务（本地或外部 API）按文档配置。

## 7. 兼容性边界与已知限制

- 仅 Windows 10/11 x64 有明确构建与运行证据；其他平台不可直接声称支持。
- 纯 `fpc` 命令行构建不受支持。

## 8. 构建与验证入口

- 按 `Build_Guide.md`：Windows 10/11 x64，安装 Lazarus（含 FPC 3.2+）并加入 PATH。
- 运行 `init_env.ps1` 初始化环境；使用 `lazbuild` 编译各 `.lpi` 工程；按 README 启动信标与工具提供者。

## 9. 复核记录与维护规则

- 本文件整理日期：2026-12-21；整理前基线提交：`83c1ddf`。
- 本次整理只新增说明文档，不改动源码、工程文件或构建脚本，不把 L2/L3 结论升级为运行级验证。
- 若在目标平台完成真实运行验证，请补充：OS 与版本、CPU 架构、编译器与版本、构建命令、运行或自测结果、日期，再把相应目标从 L2/L3 上调。
- 新增目标平台、编译器版本或条件编译分支时，须同步更新本文件与 README；若只记录理论可移植性，必须明确标注 L3 而非“已支持”。
