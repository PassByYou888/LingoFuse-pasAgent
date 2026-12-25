# zNetV2 平台、编译器与兼容性统一规范

> 适用项目：`zNetV2`（GitHub：`PassByYou888/zNetV2`）
> 规范版本：Z 系 GitHub 开源项目《平台与编译器兼容性统一规范》v1.0（2026-12-21）
> 整理基线：`main` 分支提交 `7686efd`（整理前 HEAD）；证据来自仓库 README、`docs/`、`THIRD_PARTY_NOTICES.md` 与本次文件扫描。

## 1. 规范摘要

- 项目定位：Object Pascal 网络与分布式应用内核库（CrossSocket-FPC 唯一网络接口 + C4 集群 + ZDB2/FS3）
- 实现语言：Object Pascal（Delphi 与 FPC Delphi 模式；FPC 单元首行需 `{$DEFINE FPC_DELPHI_MODE}`）
- 已验证平台与编译器：见第 3 节（只列仓库有记录者）。
- 源码设计或可移植目标：2 条，见第 4 节。
- 明确不支持或未实测：2 条，见第 4 节。
- 统一结论：Windows x64 上 FPC 3.2.2 主库/大范围/副库冒烟与 Delphi 37 编译、Lazarus 演示 96/96 + 16/16 通过；其他 OS 运行未记录。

## 2. 兼容性分级图例

- L1 运行级验证：已在目标 OS/CPU 上编译并实际运行测试、演示或自测通过。
- L2 编译级验证：已在目标 OS/CPU 上编译链接通过，但未运行或仅少量运行。
- L3 源码可用、未记录实测：源码或构建脚本面向该目标，但仓库内没有可核实的构建/运行记录；对外不宣称已支持。
- L4 明确不支持/不适用：编译期拒绝、文档明确不支持或不在项目职责范围。

## 3. 已验证环境

- FPC 3.2.2 主库冒烟：`Z.Core, Z.Net` 211,079 行、17.8 秒通过；FPC 主库大范围：`Z.Core, Z.Net, Z.Net.C4, Z.Net.C4_Console_APP, Z.ZDB2.Thread, Z.Net.C4_FS3, Z.Net.C4_UserDB` 267,863 行、24.1 秒通过；FPC 副库 `sec.Core, sec.Net, sec.Net.C4` 255,543 行、23.0 秒通过。
- Delphi 37.0：`_1400_HelloServer` 237,170 行、4.58 秒通过，exe 5.9 MB。
- Lazarus `lazbuild`：`demos\lazarus\ZNet_Demo` 96/96 通过；`demos\lazarus\CrossScoket_Demo` 16/16 通过（以 `docs/09-FAQ.md` 实测基线为准）。

## 4. 源码设计目标、未验证平台与不支持项

源码设计或可移植目标：

- 网络后端按宿主平台自动选择：Windows IOCP、Linux/Android epoll、BSD/macOS kqueue、一套源码一套行为。
- 纯 Pascal，目标为 Delphi 与 FPC 双编译器；Linux/BSD/macOS 的实际运行验证未在仓库记录中逐项列出。

未验证或明确不支持：

- 仓库验证记录集中于 Windows x64 的 FPC 3.2.2 与 Delphi 37；其他 OS/CPU 的网络运行表现需自行验证。
- 旧 ICS、ICS9、DIOCP、Indy、Synapse、旧版 CrossSocket 接口明确废弃，不再支持。

## 5. 编译器、语言模式与构建链

- FPC 3.2.2 命令示例：`fpc -Mdelphi -FuZNetV2\source -FuZNetV2\source\sec -FiZNetV2\source -FUout -oHello.exe Hello.lpr`。
- Lazarus：`lazbuild --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec --opt=-FiZNetV2\source xxx.lpi`；Delphi 37.0 把 `source`、`source\sec` 加入搜索路径。
- 构建 V2 必须使用替换版 `Z.Define.inc`（统一到 `PhysicsIO_On_FPC_CrossSocket`），不能用母体带旧接口开关的版本。

## 6. 运行时与外部依赖

- 系统网络 API（IOCP / epoll / kqueue）；可选 `binary/dll/*.dll` 原生分配器/压缩库放到 exe 同目录或 PATH。
- `source/sec` 副库可独立编译或内置主程序，与主库同进程共存；LingoFuse 等可借此静态内置。

## 7. 兼容性边界与已知限制

- 10 万连接是设计目标与理论负载，不是单机实际上限承诺；普通机器稳定几千并发受硬件限制。
- 仓库内存基线只覆盖 Windows x64；Linux/BSD/macOS 需自测。
- `source/sec` 由 PRP 批量生成，文件编码为 GBK，工程按 UTF-8 读取时需转码。

## 8. 构建与验证入口

- FPC：把 `source`、`source\sec` 加入 `-Fu`，`source` 加入 `-Fi`；编译自己的 `.lpr`。
- Lazarus：按 FAQ 命令给 `lazbuild` 传 `--opt` 搜索路径；或打开已有 `demos\lazarus\...` 工程。
- Delphi 37：把 `source`、`source\sec` 加入搜索路径，使用替换版 `Z.Define.inc`。

## 9. 复核记录与维护规则

- 本文件整理日期：2026-12-21；整理前基线提交：`7686efd`。
- 本次整理只新增说明文档，不改动源码、工程文件或构建脚本，不把 L2/L3 结论升级为运行级验证。
- 若在目标平台完成真实运行验证，请补充：OS 与版本、CPU 架构、编译器与版本、构建命令、运行或自测结果、日期，再把相应目标从 L2/L3 上调。
- 新增目标平台、编译器版本或条件编译分支时，须同步更新本文件与 README；若只记录理论可移植性，必须明确标注 L3 而非“已支持”。
