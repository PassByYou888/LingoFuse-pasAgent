# ZNetV2 文档中心

本目录是 ZNetV2 的系统性文档。旧版 ZNet（仓库 `ZNet`，`Doc/` 下 27 篇中文 PDF + 1 篇英文手册 + 两份 README）的
技术内容已经按 V2 的现状全部重写、合并到这里；旧文里只属于上一代实现的写法（例如多网络驱动并列、旧接口单元名、
`SendDirectConsoleCmd` 这类旧命名）都改成了 V2 的对应物，并在文中标出差异。

> **先记住 V2 最重要的一条：ZNetV2 只有一个网络接口——CrossSocket-FPC。**
> ICS、ICS9、DIOCP、Indy、Synapse、旧版 CrossSocket 等网络通讯组件全部废弃，由 CrossSocket-FPC 统一替代。
> 因此 `Z.Define.inc` 不能直接用母体那份，必须用 CodeBuilder 工具目录 `ZNetV2_ReplaceCode\Z.Define.inc` 替换。
> 详见 [01 概览](01-Overview.md) 与 [07 工具链与迁移](07-Tools-Migration.md)。

## 阅读路线

| 你是…… | 建议顺序 |
| --- | --- |
| 第一次接触 ZNetV2 | [01 概览](01-Overview.md) → [02 快速开始](02-QuickStart.md) → [08 Demo 向导](08-Demos.md) |
| 要写服务端/客户端 | [03 网络内核](03-Network.md) → [04 C4 集群框架](04-C4.md) |
| 要存数据、做大文件/网盘 | [05 ZDB2 与 FS3](05-ZDB2-FS3.md) |
| 要调内核、改编译开关、查性能 | [06 内核运行时](06-Core-Runtime.md) → [09 常见坑与排查](09-FAQ.md) |
| 从旧 ZNet 迁过来 | [07 工具链与迁移](07-Tools-Migration.md) → [09 常见坑与排查](09-FAQ.md) |
| 要内置依赖、摆脱动态库 | [10 副库与 Pascal 命名重写开发体系](10-Secondary-Library.md) → [07 工具链与迁移](07-Tools-Migration.md) |

## 文档目录

| 编号 | 文档 | 内容 |
| --- | --- | --- |
| 01 | [概览](01-Overview.md) | ZNetV2 是什么、仓库结构、**唯一网络接口 CrossSocket-FPC 与替换 define**、双编译器支持 |
| 02 | [快速开始](02-QuickStart.md) | 搜索路径、Delphi / Lazarus 编译、第一个服务端与客户端 |
| 03 | [网络内核](03-Network.md) | `Z.Net`、PhysicsIO 统一门面、命令模型、双通道、p2pVM、序列包、背压与 `Send_NULL` |
| 04 | [C4 集群框架](04-C4.md) | 服务注册、DP 并网、C4AppTemplet / Console、内置部件、事件桥、CPM、XNAT、调试维护 |
| 05 | [ZDB2 与 FS3](05-ZDB2-FS3.md) | ZDB2 线程引擎、ZDB2 DataSet / SQL、FS / FS2 / FS3、网盘、海量数据与 Rolling |
| 06 | [内核运行时](06-Core-Runtime.md) | `Z.Core` 启动流程、`Z.Define.inc` 开关、线程模型、锁、MT19937、Cadencer、数据结构、OpCode |
| 07 | [工具链与迁移](07-Tools-Migration.md) | CodeBuilder 发布流水线、替换 define、sec 副库、PascalUnitRewriteTool、PascalMake、convoy、fp_compiler_test |
| 08 | [Demo 向导](08-Demos.md) | Delphi Demo 目录（Delphi）与 图形 Demo 目录（Lazarus）两套 Demo 的编号、端口、编译与运行 |
| 09 | [常见坑与排查](09-FAQ.md) | 走偏清单：define 替换、废弃接口、副库、编码、Indy 许可块、LCL 模式、部署与调优 |
| 10 | [副库与 Pascal 命名重写开发体系](10-Secondary-Library.md) | 副库 `sec.*` 是什么、与 PascalUnitRewriteTool / PRP 重写体系的挂钩、项目改依赖与主副库合并静态内置、为何仅限 Pascal 体系（LingoFuse 例） |

## 与旧文档的对应关系

| 旧 ZNet 文档（PDF / README） | 重构后并入 |
| --- | --- |
| ZNet 使用手册（42 页） | 01 / 03 / 04 / 06 / 09 |
| zDefine 过程定义详解 | 06 内核运行时（编译开关一览） |
| 内核库启动流程、锁复用、Soft Synchronize、双主线程、CPS、TCompute | 06 内核运行时 |
| 序列化的命令队列机制、Zserver 的序列包机制 | 03 网络内核 |
| ZS 的 p2pVM 隧道技术两篇、双通道机制详解 | 03 网络内核 |
| 理解 C4 应用模型、C4 中的 DP 并网、事件桥、主循环、高并发电分流（1/2）、调试与维护、价值与风险 | 04 C4 集群框架 |
| 理解 C4 的 FS、FS2.0、FS3、ZDB2 大数据库、1 亿条规模性能与 Flush | 05 ZDB2 与 FS3 |
| 简单写篇 ZNet 的服务器架构原则、推翻旧项目和 web 接入 | 04 / 09 |
| Z.Number、Z.MemoryRaster、Cadencer、运动库、Line2D.Templet、数据发行包、多 AI 引擎 | 06 内核运行时（周边库一节） |
| 旧 README.md / README_EN.md | 仓库根 `README.md` / `README_EN.md` |

> 文档原则：只写 V2 源码与发行流水线里真实成立的东西。旧接口一律按“已废弃、由 CrossSocket-FPC 取代”处理；
> 没有源码依据的旧说法不搬。