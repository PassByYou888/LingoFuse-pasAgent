# 01 概览：ZNetV2 是什么

ZNetV2 是 Z 系网络与分布式应用的**第二代内核库**，由老张（PassByYou888）以 MIT 许可开源。它把旧版 ZNet
的“网络服务器 + C4 集群 + 大数据库 + 文件系统”整合成一套可被 Delphi 与 Free Pascal（Lazarus）双编译器直接引用的
Pascal 单元，目标是用纯 Pascal 支撑高并发服务器、点对点隧道、分布式计算与海量数据存储。

## 1. 一句话说清 V2 与旧 ZNet 的关系

- 旧 ZNet 是 2018–2020 年代的上一代实现：同一套上层 API 之下并列了七八种网络通讯组件（ICS、ICS9、DIOCP、Indy、
  Synapse、旧版 CrossSocket……），由 `Z.Define.inc` 里的 `PhysicsIO_On_*` 开关多选一，使用体验和编译组合都很重。
- **ZNetV2 只剩一个网络接口：CrossSocket-FPC。** 其他网络接口全部废弃。CrossSocket-FPC 是 ZNetV2 专门优化的定制化网络接口，已经可以替代所有旧的网络通讯
  组件——Windows 走 IOCP，Linux 走 epoll，BSD/macOS 走 kqueue，一套源码、一套行为。它的网络构件体系按 10 万连接并发设计，在 IOCP / epoll 接口层面跑到 10 万连接是可以的；但 10 万只是理论上的负载数字，不是实际单机承诺，真实上限受 CPU 处理与负载能力、内存、硬盘与存储等硬件条件限制，普通机器能稳定承载几千并发就已到合理区间。
- 因此 **`Z.Define.inc` 必须换**：母体根目录 `<core-lib>\Z.Define.inc` 仍然带着旧的多接口开关（ICS / ICS9 / DIOCP / Synapse /
  旧 CrossSocket 等），不能拿来构建 V2；要使用 CodeBuilder 工具目录里的替代版
  `<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc`（14,290 字节）。这份 define 已经把旧接口开关删掉，
  统一到 `PhysicsIO_On_FPC_CrossSocket`。配套的还有同目录的 `Z.Net.PhysicsIO.pas` 门面，它把
  `TPhysicsServer / TPhysicsClient` 固定别名到 `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket`。
- 上层业务（`Z.Net` 命令模型、C4、ZDB2、FS3）在 V2 中不感知物理驱动；旧代码里出现 `Z.Net.Server.Synapse` 之类单元或
  类型，属于上一代写法，要迁移到 `Z.Net.PhysicsIO` 门面，而不是去“切换驱动”。

> 这一条是所有坑里最容易走偏的：如果拿到的是母体 `<core-lib>\Z.Define.inc` 构建出来的树，它看起来也能编译，但里面还挂着
> 已废弃接口的开关与单元，和 ZNetV2 单接口的定位不一致。**认准 ReplaceCode 子目录里的那份 define。**

## 2. 仓库里有什么

| 目录 | 内容 | 说明 |
| --- | --- | --- |
| `source\` | 主库 `Z.*.pas` | 279 个顶层文件（含 `Z.Define.inc`、`include_path.txt`），全部用替换版 define 统一口径 |
| `source\sec\` | 副库 `sec.*.pas` | 265 个文件（261 个 `sec.*` + 4 个 `Z.MD5_*` 汇编/目标文件），由 `ZNetV2_Secondary_Model.OX2` 经 PRP 批量改名生成；`sec.*` 的 `uses` 全部引用 `sec.*`，可单独编译或内置进主程序，摆脱外部依赖 |
| `binary\` | 动态库 | `dll\` 下 zDB2/ZDB/密码学相关二进制与调用说明，供 `external` 声明直接引用 |
| `convoy\` | 迁移工具 | 旧 ZNet → ZNetV2 源码改写工具的 `.lpi/.lpr`、`ZNet_To_ZNetV2_Model.pas` 与使用文档 |
| `fp_compiler_test\` | 编译器自检 | FPC 下 `test_.lpi`、`test_shell_runner.lpi` 两个测试工程，搜索路径写 `..\source`、`..\source\sec` |
| `demos\` | 示例工程 | `demos\delphi\`（源自 Delphi Demo 目录）与 `demos\lazarus\`（源自 图形 Demo 目录）各含 `ZNet_Demo`（编号 1400–1498）与 `CrossScoket_Demo`（1150–1164） |
| `docs\` | 本文档 | 11 篇系统性文档（含本目录 `README.md`） |
| `README.md` / `README_EN.md` | 仓库首页 | 中英文入口 |
| `LICENSE` | MIT | Copyright (c) 2026 老张 |

## 3. 技术定位（V2 的能力面）

- **网络层**：`Z.Net`（命令队列、双通道、序列包、p2pVM 隧道、认证与加密）、`Z.Net.C4`（分布式服务与计算框架）、
  `Z.Net.C4_FS` / `C4_FS2` / `C4_FS3`（分布式文件系统与网盘）、`Z.Net.C4_UserDB`（用户库）。
- **存储层**：`Z.ZDB2`（分片线程引擎）、`Z.ZDB2.DataSet`（内存数据集 + SQL 子集）、`Z.ZDB2.FileEncoder`
  （索引文件/海量条目/Rolling 滚动存储）、`Z.FragmentBuffer`（定长分片缓冲）。
- **内核层**：`Z.Core`（启动、线程池、调度器、锁、事件、MT19937、时间轮 `TCadencer`）、`Z.Status`、
  `Z.General.Number`（`Z.Number` 数值库）、`Z.FP.Net.*CrossSocket`（跨平台 socket 引擎）。
- **外围**：`Z.MemoryRaster`（光栅内存与像素处理）、`Z.Line2D.Templet`（2D 线段模板）、运动库、数据发行包、
  多 AI 引擎接入等（见 06 文档“周边库”一节）。

## 4. 双编译器与平台

| 编译器 | 版本 | 状态 | 说明 |
| --- | --- | --- | --- |
| Delphi | 37.0（RAD Studio 13，Win32/Win64） | 支持 | `demos\delphi` 直接 `dcc32`/IDE 编译 |
| Free Pascal | 3.2.2（x86_64-win64） | 支持 | 配合 Lazarus（`lazbuild`）或纯 `fpc` 命令行 |
| Linux | x86_64 | 支持 | CrossSocket-FPC 自动切 epoll；`fp_compiler_test` 可验证 |

源码统一为带 BOM 的 UTF-8；`Z.Define.inc` 在 FPC 下自动切 `{$MODE delphi}`，保证与 Delphi 语法一致。

## 5. 发行产物的生成方式（一句话）

整个 `source\`（主库 + `sec\` 副库）不是手改出来的，而是由 `SourceCodeBuilderTool.exe` 按 `ZNetV2.code_cfg` 的规则
从母体 `<core-lib>` 组织、打头注释、投放替换 define、并生成材料；再现性由两份配置文件 + 一份 OX2 模型保证。细节见 07 文档。

## 6. 本仓库的增量内容（相对旧 `zNetV2` 仓库）

1. 保持原 CodeBuilder 机制（32 条规则）不改，延续主库 + `sec\` 副库 + `binary\` + `convoy\` + `fp_compiler_test\` 布局；
2. `Z.Define.inc` 明确使用 `ZNetV2_ReplaceCode` 替换版（旧接口全删，仅 CrossSocket-FPC）；
3. 增量加入 `demos\`（S/Q 两盘的 Delphi/Lazarus Demo，经白名单过滤）；
4. 增量加入系统性的 `docs\` 与重写的中英文 README；
5. 全量编译验证：FPC 主库/副库冒烟、Delphi `_1400_HelloServer`、Lazarus 96+16 个 Demo 工程全量 `lazbuild`。