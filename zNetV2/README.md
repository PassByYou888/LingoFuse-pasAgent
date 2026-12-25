# ZNetV2

> **开发理念：以人类为中心，借助 AI 的力量。** 老张的所有项目都坚持这一原则：离开 AI 之后，人类仍然可以胜任并接手现有的开发。例如，你现在使用一个仓库的代码继续开发，可以完全脱离 AI，依靠源码、文档和常规工程流程独立完成；AI 只是加速开发的力量，不是接手项目的门槛。

Z 系第二代网络与分布式应用内核库 —— 纯 Pascal，Delphi / Free Pascal（Lazarus）双编译器支持。

**ZNetV2 只有一个网络接口：CrossSocket-FPC。** ICS、ICS9、DIOCP、Indy、Synapse、旧版 CrossSocket 等网络通讯组件全部废弃，由 CrossSocket-FPC 统一替代。

CrossSocket-FPC 是 ZNetV2 专门优化、量身定制的网络接口，新版后台覆盖全部 FPC 版本，核心底层经过深度优化。它的整套网络构件体系按 10 万连接并发设计：在 Windows IOCP、Linux epoll 这类事件驱动后端上，接口层面跑到 10 万连接是可以的。但 10 万只是理论上的负载数字，不是实际上限承诺——真实机器拉不到这么高，普通机器能稳定扛住几千并发就已经差不多到顶了，即使大量开并行、把连接分散开也一样；实际上限受 CPU 处理与负载能力、内存、硬盘与存储等硬件条件限制。

也正因为只有一个接口，构建 V2 必须使用替换版 `Z.Define.inc`（见下文），它删除了旧接口开关，统一到 `PhysicsIO_On_FPC_CrossSocket`。

---

## 单一网络接口

CrossSocket-FPC 按宿主平台自动选择事件驱动后端：Windows 走 IOCP，Linux 走 epoll，BSD 与 macOS 走 kqueue，一套源码、一套行为。这套接口是 ZNetV2 专门优化的定制化实现，整套网络构件体系具备 10 万连接并发的架构能力，但 10 万只是理论负载数字，实际单机容量仍取决于 CPU、内存与存储等硬件条件。上层应用不直接接触平台驱动，而是统一经过 `Z.Net.PhysicsIO` 门面访问网络。

```mermaid
flowchart TD
    App["上层应用：Z.Net / C4 / ZDB2 / FS3"] --> Facade["Z.Net.PhysicsIO 统一门面"]
    Facade --> CS["CrossSocket-FPC 唯一网络接口"]
    CS --> Win["Windows：IOCP"]
    CS --> Linux["Linux：epoll"]
    CS --> BSD["BSD / macOS：kqueue"]
```

---

## 仓库结构

仓库根目录下的 `source\` 是主库，包含 `Z.*.pas`、替换版 `Z.Define.inc` 与 `include_path.txt`；`source\sec\` 是副库 `sec.*.pas`，由 `ZNetV2_Secondary_Model.OX2` 经 PRP 批量生成，可独立编译或内置进主程序，它与 Pascal 命名重写开发体系的挂钩见下文“副库与 Pascal 命名重写开发体系”。

其余目录的用途是：`binary\` 存放动态库（`dll\`）与说明，`convoy\` 存放旧 ZNet → ZNetV2 源码迁移工具，`fp_compiler_test\` 存放 FPC 编译器自检工程，`demos\` 按 `delphi\`（来自 Delphi Demo 目录）与 `lazarus\`（来自 图形 Demo 目录）分组、各含 `ZNet_Demo` 96 个工程和 `CrossScoket_Demo` 16 个工程，`docs\` 收录 11 篇系统性文档（入口为 [`docs/README.md`](docs/README.md)）。根目录另有 `LICENSE`（MIT License）、`llms.txt` 以及中英文首页。

---

## 副库与 Pascal 命名重写开发体系

`source\sec\` 是主库的副库：把主库 `Z.*` 的一份副本按统一模型整体改名为 `sec.*`，单元名、`uses` 与 include 同步切换，主库的 `Z.*` 一个字母不动，所以副库既能独立编译、独立打包，也能内置进主程序，并与主库在同一进程里共存。这套能力与 Z 系的 **Pascal 命名重写开发体系** 直接挂钩，落地工具是 PascalUnitRewriteTool（`PascalRewriteModel.exe` 图形建模器、`PascalRewriteModelCli.exe` 命令行建模器、批量执行器 `PRP.exe`，核心引擎为 `Z.Pascal_Code_Tool.pas`）。它读取 `.OX2` 模型里的 Unit（文件与单元改名）、Pattern（Pascal 符号改名）、Custom（按后缀的文本替换）三类规则，对整棵 Pascal 源码树做批量改写，本仓库的副库就是 `ZNetV2_Secondary_Model.OX2`（280 条 Unit 加 47 条 Pattern）的产物。

对基于 ZNet 开发的项目系统来说，标准玩法是：项目先在主库 `Z.*` 上正常开发；需要摆脱主库依赖或把依赖静态内置时，用重写体系给项目建一份把 `Z.*` 改写成 `sec.*` 的模型并执行 PRP，让项目不再依赖 `Z.*`，而是依赖 `sec.*`（ZNet 副库）编译。改写完成后，主库和副库就能合并进同一个 Pascal 工程：改过的项目代码只认 `sec.*`，仍走主库的模块继续用 `Z.*`，两套命名空间互不冲突、可在同一进程里共存，最终把网络与分布式运行时静态编进同一个可执行文件。LingoFuse 就是这条路的例子：常规分发靠动态库加 C ABI 给各种语言调用，而在 Pascal 体系里用副库技术把它的 ZNetV2 依赖改成 `sec.*` 后，就可以直接跳过动态库、静态内置运行时。这套体系仅限 Pascal 体系（Delphi、FPC、Lazarus）使用，因为重写对象是 Pascal 的单元、`uses`、include 与标识符；C#、Python、Go、C++ 等其它语言没有这条源码级重写链路，仍然得老老实实走 LingoFuse 动态库的 C ABI。

```mermaid
flowchart TD
    A["基于 ZNet 的项目系统（uses Z.*）"] --> B["PascalUnitRewriteTool 建模：Z.* 改为 sec.*"]
    B --> C["PRP.exe 批量改写项目源码"]
    C --> D["项目改为依赖 sec.*（ZNet 副库）"]
    D --> E["主库与副库合并进同一 Pascal 工程"]
    E --> F["静态内置进可执行文件，无需动态库"]
```

完整说明、落地步骤与边界见 [`docs/10-Secondary-Library.md`](docs/10-Secondary-Library.md)。

---

## 快速开始

把 `source\` 与可选的 `source\sec\` 加入编译器搜索路径，网络访问统一走 `Z.Net.PhysicsIO`。FPC 3.2.2 命令行用法如下（`fpc` 需在 PATH 中，或替换为本机 fpc.exe 的完整路径）：

```bat
mkdir out
fpc -Mdelphi -FuZNetV2\source -FuZNetV2\source\sec -FiZNetV2\source -FUout -oHello.exe Hello.lpr
```

Lazarus 请用 `lazbuild --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec --opt=-FiZNetV2\source xxx.lpi`；Delphi 37.0 直接把 `source`、`source\sec` 加入搜索路径即可。完整步骤见 [`docs/02-QuickStart.md`](docs/02-QuickStart.md)。

```pascal
uses Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO;   // 唯一物理网络门面：TPhysicsServer / TPhysicsClient
```

---

## 关于 `Z.Define.inc`

母体根目录的 `Z.Define.inc` 仍带着旧一代多接口开关（ICS / ICS9 / DIOCP / Synapse / 旧 CrossSocket 等），属于开发期遗留，不能用于 V2。V2 使用 CodeBuilder 工具目录 `ZNetV2_ReplaceCode\Z.Define.inc` 中的替换版：它删除了上述旧接口开关，统一到 `PhysicsIO_On_FPC_CrossSocket`；同目录的 `Z.Net.PhysicsIO.pas` 把 `TPhysicsServer / TPhysicsClient` 固定别名到 `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket`。发布树中的 `source\Z.Define.inc` 就是这份替换版（经 CodeBuilder 的 Rule_13 投放）。详细说明与自检命令见 [`docs/01-Overview.md`](docs/01-Overview.md) 与 [`docs/07-Tools-Migration.md`](docs/07-Tools-Migration.md)。

---

## 文档

`docs\` 目录的十一篇文档按顺序是：[01 概览](docs/01-Overview.md)介绍 V2 与旧 ZNet 的关系及仓库内容，[02 快速开始](docs/02-QuickStart.md)给出编译与最小示例，[03 网络内核](docs/03-Network.md)讲解命令模型与通道机制，[04 C4 集群框架](docs/04-C4.md)说明服务注册与分布式计算，[05 ZDB2 与 FS3](docs/05-ZDB2-FS3.md)覆盖存储与分布式文件系统，[06 内核运行时](docs/06-Core-Runtime.md)梳理启动流程与线程设施，[07 工具链与迁移](docs/07-Tools-Migration.md)记录 CodeBuilder 与迁移工具用法，[08 Demo 向导](docs/08-Demos.md)说明示例工程的组织与运行，[09 常见坑与排查](docs/09-FAQ.md)汇总常见问题，[10 副库与 Pascal 命名重写开发体系](docs/10-Secondary-Library.md)讲清副库 `sec.*`、项目重写与静态内置的完整体系；各篇的总入口是 [`docs/README.md`](docs/README.md)。

---

## 旧文档的归宿

旧 `ZNet` 仓库 `Doc\` 下的 27 篇中文 PDF、`Doc_EN\ZNet_Manual_EN.pdf` 以及两份 README 已全部消化、按 V2 现状重构并并入 `docs\`；对应关系见 [`docs/README.md`](docs/README.md)。旧接口相关写法一律按“已废弃，由 CrossSocket-FPC 取代”处理。

---

## 版权与授权协议

本仓库的网络运行时源码、文档、演示与整理工作由老张（PassByYou888）编写，按根目录 [`LICENSE`](LICENSE) 的 **MIT License** 发布（Copyright (c) 2026 老张）。其中 CrossSocket-FPC 是老张借鉴旧版 Delphi CrossSocket 的设计思路后从头独立重写的实现，已获原作者同意，按老张 MIT 发布，不继承参考仓库的 LGPL-3.0；再分发时保留版权声明与许可声明。

`source/` 中包含以下第三方组件或历史来源（部分文件头在整理时被统一为 LaoZhang MIT，不改变原归属）：`Z.Delphi.JsonDataObjects.pas`（JsonDataObjects，MIT，Copyright (c) 2015-2016 Andreas Hausladen）；`Z.MD5.pas` 与汇编（Peter Sawatzki / Maxim Masiutin，MPL-2.0 或 LGPL-3.0-or-later 双许可）；Blowfish（mbed TLS 移植，Apache-2.0，ARM Limited）；Serpent（官方参考实现移植，上游未附明确许可文本，列为残余风险）；`Z.AES.pas`（历史来源注释：EldoS / Alexander Ionov）与 `Z.Int128.pas`（历史来源注释：eStreamSoftware/delphi-int128）。这些组件适用其原许可，应保留归属与许可声明。

`binary/` 随附的第三方原生 DLL 包括 jemalloc（BSD-2-Clause）、mimalloc（MIT，Microsoft）、Snappy（BSD-3-Clause）以及 tcmalloc（来源待核实：Google tcmalloc 为 Apache-2.0，gperftools 为 BSD-3-Clause）；它们不是本仓库原创，再分发前须按实际 DLL 来源补齐并保留对应许可文本。本仓库按“现状”提供，不附带专利或权利无瑕疵担保。

---

## 项目依赖关系

- 本仓库为独立项目，未声明对其他同系列仓库的强制依赖；构建与运行所需的工具链、第三方组件与模型等条件见上文对应章节。

---

## 技术体系构成

按项目源码文件归类：

- 服务器体系：网络底层与 IO 引擎（S03）、传统 ZNet 直连网络（S04）、C4 服务器（S05）、服务器 VM（S06）
- 基础库体系（S01）
- 对象数据与存储体系（S02）
- 脚本引擎与 Pascal VM 体系（S08）

---

## 代码量统计

- 代码行（非空、非注释）：770,242 行
- 物理行：962,109 行
- 代码文件：1,030 个
- 语言构成：Pascal 767,940 行（99.7%）；Shell/Bat/PS 1,310 行（0.2%）；ASM 830 行（0.1%）；Python 162 行（0.0%）
- 统计口径：代码行为非空且非注释行，不统计二进制、窗体与工程描述文件。

---

## AI 重生成成本假设估算

> 说明：本仓库代码不一定是全部由 AI 生成，很多可能由人工编写；以下仅为“如果本项目全部代码由 AI 从零重新生成”的假设性估算，不代表实际发生费用。价格按 2026 年 12 月 API 标价（1 美元 ≈ 7.1 元人民币）；假设白天工作（不使用 DeepSeek 夜间空闲折扣），按统计学估算，平均每个项目会失败 3 次以上；这里按 3 次失败保守计算（1 次成功 + 3 次失败重试，共 4 次尝试），每轮尝试按源码 token 的输入 5 倍、输出 2 倍计算，不含缓存与 Batch 折扣。
>
> 所有项目都不是凭空造出来的，而是在反反复复的失败、跌倒与重试中不断尝试做出来的，这也是 AI 智能体开发项目的常态。在智能体与 AI 时代普及之前，作者经常推翻自己的设计与架构；每一次推翻都是一次进步，每一次推翻也都是从头再来。大家可以从 ZServer4D，以及从 ZNet 到 ZNetV2 等项目的演进中看到这种蛛丝马迹。

- 源码规模：约 9,490,075 tokens（按 3.34 字符/token 抽样换算）
- 假设 token 消耗：输入约 189,801,500 tokens、输出约 75,920,600 tokens
- DeepSeek（deepseek-v4-pro 白天价）：约 ¥3,758（$529）
- Claude（Claude Sonnet 5.5/5.6）：约 ¥8,086（$1,139）
- GPT（GPT-6.2 Sol）：约 ¥8,086（$1,139）

---

## 全部 Demo 界面截图

`demos\` 下的可视演示全部列在这里：Delphi 版 107 张（`ZNet_Demo` 91 张 + `CrossScoket_Demo` 16 张），Lazarus 版 112 张（`ZNet_Demo` 96 张 + `CrossScoket_Demo` 16 张），合计 219 张，统一以质量 50 的 JPG 存放在 `demos/screenshots/`。Delphi 侧有 5 个控制台工具（`_1493_EchoProbe`、`_1493_LoadServer`、`_1493_LoadClient`、`_1494_LinkTest`、`_1496_NetProbe`）、2 个纯单元测试目录（`_1488_ParallelDigest` 里的 `_1488_DigestCoreTest`、`_1490_SyncCore` 里的 `_1490_PatchCoreTest`）和 1 个纯脚本验证目录（`_1494_CrossPlatformLab`），都没有可截取的窗口；这些条目在 Lazarus 侧以窗体重建，因此只出现在 Lazarus 图库里。

### Delphi · ZNet_Demo（91 张）

**`_1400_HelloServer` — ZNet 命令实验台（服务端）：监听 9820，注册回声、通知、流数据、快照等六类命令并在日志中展示收发**

![delphi _1400_HelloServer](demos/screenshots/delphi/_1400_HelloServer_screen.jpg)

**`_1400_ZNetSuite` — ZNet 套件演示：用一个普通窗口串起命令、流、文件、会话等基础能力**

![delphi _1400_ZNetSuite](demos/screenshots/delphi/_1400_ZNetSuite_screen.jpg)

**`_1401_HelloClient` — ZNet 命令实验台（客户端）：连接 9820 服务端，逐项发送六类命令并显示往返结果**

![delphi _1401_HelloClient](demos/screenshots/delphi/_1401_HelloClient_screen.jpg)

**`_1402_FileServer` — 双隧道文件服务（服务端）：控制通道与文件通道分离，从共享目录提供文件下载**

![delphi _1402_FileServer](demos/screenshots/delphi/_1402_FileServer_screen.jpg)

**`_1403_FileClient` — 双隧道文件服务（客户端）：通过双隧道从 1402 服务端拉取文件并显示进度**

![delphi _1403_FileClient](demos/screenshots/delphi/_1403_FileClient_screen.jpg)

**`_1404_ChunkServer` — 大流分片监视台（服务端）：接收大块流数据并按分片统计到达情况**

![delphi _1404_ChunkServer](demos/screenshots/delphi/_1404_ChunkServer_screen.jpg)

**`_1405_ChunkClient` — 大流分片监视台（客户端）：向 1404 服务端分片发送大块流并观察发送节奏**

![delphi _1405_ChunkClient](demos/screenshots/delphi/_1405_ChunkClient_screen.jpg)

**`_1406_RadioServer` — 广播台（服务端）：向多个在线客户端广播消息并统计送达**

![delphi _1406_RadioServer](demos/screenshots/delphi/_1406_RadioServer_screen.jpg)

**`_1407_RadioClient` — 广播台（客户端）：连接 1406 服务端接收广播消息**

![delphi _1407_RadioClient](demos/screenshots/delphi/_1407_RadioClient_screen.jpg)

**`_1408_CodecServer` — 结构化字段编解码台（服务端）：用 Z.DFE 编解码结构化字段并回显**

![delphi _1408_CodecServer](demos/screenshots/delphi/_1408_CodecServer_screen.jpg)

**`_1409_CodecClient` — 结构化字段编解码台（客户端）：组装结构化字段发往 1408 并显示解码结果**

![delphi _1409_CodecClient](demos/screenshots/delphi/_1409_CodecClient_screen.jpg)

**`_1410_BenchServer` — 延迟压测台（服务端）：接收请求并回应，统计往返延迟**

![delphi _1410_BenchServer](demos/screenshots/delphi/_1410_BenchServer_screen.jpg)

**`_1411_BenchClient` — 延迟压测台（客户端）：向 1410 连续发包测量延迟分布**

![delphi _1411_BenchClient](demos/screenshots/delphi/_1411_BenchClient_screen.jpg)

**`_1412_BufferServer` — 完整缓冲台（服务端）：演示 CompleteBuffer 整包接收模式**

![delphi _1412_BufferServer](demos/screenshots/delphi/_1412_BufferServer_screen.jpg)

**`_1413_BufferClient` — 完整缓冲台（客户端）：向 1412 发送完整缓冲区并检查回执**

![delphi _1413_BufferClient](demos/screenshots/delphi/_1413_BufferClient_screen.jpg)

**`_1414_SessionServer` — 多会话定向台（服务端）：管理多个会话并按目标定向投递消息**

![delphi _1414_SessionServer](demos/screenshots/delphi/_1414_SessionServer_screen.jpg)

**`_1415_SessionClient` — 多会话定向台（客户端）：建立多会话并验证定向消息**

![delphi _1415_SessionClient](demos/screenshots/delphi/_1415_SessionClient_screen.jpg)

**`_1416_StreamServer` — 遥测订阅台（服务端）：按订阅向客户端推送遥测流**

![delphi _1416_StreamServer](demos/screenshots/delphi/_1416_StreamServer_screen.jpg)

**`_1417_StreamClient` — 遥测订阅台（客户端）：订阅并接收 1416 推送的遥测数据**

![delphi _1417_StreamClient](demos/screenshots/delphi/_1417_StreamClient_screen.jpg)

**`_1418_PushServer` — 服务端推送台（服务端）：主动向客户端推送消息**

![delphi _1418_PushServer](demos/screenshots/delphi/_1418_PushServer_screen.jpg)

**`_1419_PushClient` — 服务端推送台（客户端）：连接 1418 接收服务端主动推送**

![delphi _1419_PushClient](demos/screenshots/delphi/_1419_PushClient_screen.jpg)

**`_1420_StableServer` — 断线保持台（服务端）：演示会话保持与断线后的状态恢复**

![delphi _1420_StableServer](demos/screenshots/delphi/_1420_StableServer_screen.jpg)

**`_1421_StableClient` — 断线保持台（客户端）：模拟断开重连并验证会话保持**

![delphi _1421_StableClient](demos/screenshots/delphi/_1421_StableClient_screen.jpg)

**`_1422_C4Server` — ZNet C4 服务台（服务端）：启动 C4 服务宿主并注册服务**

![delphi _1422_C4Server](demos/screenshots/delphi/_1422_C4Server_screen.jpg)

**`_1423_C4Client` — C4 客户端控制台：连接 C4 服务、查看服务列表并调用**

![delphi _1423_C4Client](demos/screenshots/delphi/_1423_C4Client_screen.jpg)

**`_1424_PoolServer` — C4 服务池（服务端）：多个 C4 服务组成服务池对外提供**

![delphi _1424_PoolServer](demos/screenshots/delphi/_1424_PoolServer_screen.jpg)

**`_1425_PoolClient` — 服务池客户端：从 C4 服务池中选择并调用服务**

![delphi _1425_PoolClient](demos/screenshots/delphi/_1425_PoolClient_screen.jpg)

**`_1426_NatServer` — XNAT 内网穿透（公网侧）：公网会合点，转发内网侧连接**

![delphi _1426_NatServer](demos/screenshots/delphi/_1426_NatServer_screen.jpg)

**`_1427_NatClient` — XNAT 内网穿透（内网侧）：把内网服务映射到公网侧**

![delphi _1427_NatClient](demos/screenshots/delphi/_1427_NatClient_screen.jpg)

**`_1428_C4NatServer` — ZNet 内网命令网关（公网侧）：通过 XNAT 把 C4 命令转发到内网**

![delphi _1428_C4NatServer](demos/screenshots/delphi/_1428_C4NatServer_screen.jpg)

**`_1429_C4NatClient` — 内网命令网关（内网侧）：在内网执行公网侧转发的 C4 命令**

![delphi _1429_C4NatClient](demos/screenshots/delphi/_1429_C4NatClient_screen.jpg)

**`_1430_JobServer` — 远程任务队列（工作端）：接收并执行派发的远程任务**

![delphi _1430_JobServer](demos/screenshots/delphi/_1430_JobServer_screen.jpg)

**`_1431_JobClient` — 远程任务队列（派活端）：向工作端派发任务并回收结果**

![delphi _1431_JobClient](demos/screenshots/delphi/_1431_JobClient_screen.jpg)

**`_1432_MetricServer` — C4 指标台（服务端）：上报与汇总运行指标**

![delphi _1432_MetricServer](demos/screenshots/delphi/_1432_MetricServer_screen.jpg)

**`_1433_MetricClient` — C4 指标台（客户端）：连接 1432 上报并查看指标**

![delphi _1433_MetricClient](demos/screenshots/delphi/_1433_MetricClient_screen.jpg)

**`_1434_AlertServer` — C4 告警台（服务端）：接收与分发告警**

![delphi _1434_AlertServer](demos/screenshots/delphi/_1434_AlertServer_screen.jpg)

**`_1435_AlertClient` — C4 告警台（客户端）：向 1434 发送并查看告警**

![delphi _1435_AlertClient](demos/screenshots/delphi/_1435_AlertClient_screen.jpg)

**`_1436_PresenceServer` — C4 在线名录（服务端）：维护在线成员名单**

![delphi _1436_PresenceServer](demos/screenshots/delphi/_1436_PresenceServer_screen.jpg)

**`_1437_PresenceClient` — C4 在线名录（客户端）：登记在线并查看名录**

![delphi _1437_PresenceClient](demos/screenshots/delphi/_1437_PresenceClient_screen.jpg)

**`_1438_WatchServer` — C4 水位看门狗（服务端）：监控阈值水位并记录触发**

![delphi _1438_WatchServer](demos/screenshots/delphi/_1438_WatchServer_screen.jpg)

**`_1439_WatchClient` — C4 水位看门狗（客户端）：连接 1438 查看水位与触发记录**

![delphi _1439_WatchClient](demos/screenshots/delphi/_1439_WatchClient_screen.jpg)

**`_1440_AuditServer` — C4 巡检报告站（服务端）：接收巡检结果并生成报告**

![delphi _1440_AuditServer](demos/screenshots/delphi/_1440_AuditServer_screen.jpg)

**`_1441_AuditClient` — C4 巡检报告站（客户端）：提交巡检项并查看报告**

![delphi _1441_AuditClient](demos/screenshots/delphi/_1441_AuditClient_screen.jpg)

**`_1442_RandServer` — C4 取号机（服务端）：发放递增号码**

![delphi _1442_RandServer](demos/screenshots/delphi/_1442_RandServer_screen.jpg)

**`_1443_RandClient` — C4 取号机（客户端）：向 1442 取号并核对**

![delphi _1443_RandClient](demos/screenshots/delphi/_1443_RandClient_screen.jpg)

**`_1444_ConfServer` — C4 配置中心（服务端）：集中保存配置并下发**

![delphi _1444_ConfServer](demos/screenshots/delphi/_1444_ConfServer_screen.jpg)

**`_1445_ConfClient` — C4 配置中心（客户端）：读取与更新配置**

![delphi _1445_ConfClient](demos/screenshots/delphi/_1445_ConfClient_screen.jpg)

**`_1446_AliasServer` — C4 名字簿（服务端）：维护名称到地址的映射**

![delphi _1446_AliasServer](demos/screenshots/delphi/_1446_AliasServer_screen.jpg)

**`_1447_AliasClient` — C4 名字簿（客户端）：注册与查询名字**

![delphi _1447_AliasClient](demos/screenshots/delphi/_1447_AliasClient_screen.jpg)

**`_1448_KVServer` — C4 小数据仓（服务端）：提供键值存取**

![delphi _1448_KVServer](demos/screenshots/delphi/_1448_KVServer_screen.jpg)

**`_1449_KVClient` — C4 小数据仓（客户端）：读写键值并查看结果**

![delphi _1449_KVClient](demos/screenshots/delphi/_1449_KVClient_screen.jpg)

**`_1450_LogServer` — C4 日志池（服务端）：汇聚客户端日志**

![delphi _1450_LogServer](demos/screenshots/delphi/_1450_LogServer_screen.jpg)

**`_1451_LogClient` — C4 日志池（客户端）：向 1450 写入日志**

![delphi _1451_LogClient](demos/screenshots/delphi/_1451_LogClient_screen.jpg)

**`_1452_AccServer` — C4 账号台（服务端）：账号注册与校验**

![delphi _1452_AccServer](demos/screenshots/delphi/_1452_AccServer_screen.jpg)

**`_1453_AccClient` — C4 账号台（客户端）：注册、登录与查看账号状态**

![delphi _1453_AccClient](demos/screenshots/delphi/_1453_AccClient_screen.jpg)

**`_1454_DirServer` — C4 服务目录（服务端）：发布与查询服务目录**

![delphi _1454_DirServer](demos/screenshots/delphi/_1454_DirServer_screen.jpg)

**`_1455_DirClient` — C4 服务目录（客户端）：浏览服务目录**

![delphi _1455_DirClient](demos/screenshots/delphi/_1455_DirClient_screen.jpg)

**`_1456_ChestServer` — C4 文件柜（服务端）：保存与取出文件**

![delphi _1456_ChestServer](demos/screenshots/delphi/_1456_ChestServer_screen.jpg)

**`_1457_ChestClient` — C4 文件柜（客户端）：上传、下载与浏览文件**

![delphi _1457_ChestClient](demos/screenshots/delphi/_1457_ChestClient_screen.jpg)

**`_1458_GateServer` — C4 门禁台（服务端）：校验口令并放行**

![delphi _1458_GateServer](demos/screenshots/delphi/_1458_GateServer_screen.jpg)

**`_1459_GateClient` — C4 门禁台（客户端）：申请通行并查看鉴权结果**

![delphi _1459_GateClient](demos/screenshots/delphi/_1459_GateClient_screen.jpg)

**`_1460_SweepServer` — C4 柜子清理台（服务端）：按策略清理文件柜**

![delphi _1460_SweepServer](demos/screenshots/delphi/_1460_SweepServer_screen.jpg)

**`_1461_SweepClient` — C4 柜子清理台（客户端）：发起清理并查看统计**

![delphi _1461_SweepClient](demos/screenshots/delphi/_1461_SweepClient_screen.jpg)

**`_1462_SweepStaffServer` — C4 人员清理台（服务端）：清理过期人员记录**

![delphi _1462_SweepStaffServer](demos/screenshots/delphi/_1462_SweepStaffServer_screen.jpg)

**`_1463_SweepStaffClient` — C4 人员清理台（客户端）：触发人员清理并查看结果**

![delphi _1463_SweepStaffClient](demos/screenshots/delphi/_1463_SweepStaffClient_screen.jpg)

**`_1464_TransitServer` — C4 中转站（服务端）：作为中转缓存转发数据**

![delphi _1464_TransitServer](demos/screenshots/delphi/_1464_TransitServer_screen.jpg)

**`_1465_TransitClient` — C4 中转站（客户端）：经 1464 中转收发**

![delphi _1465_TransitClient](demos/screenshots/delphi/_1465_TransitClient_screen.jpg)

**`_1466_FastCopyServer` — C4 共享仓（服务端）：共享文件源，支持快速复制**

![delphi _1466_FastCopyServer](demos/screenshots/delphi/_1466_FastCopyServer_screen.jpg)

**`_1467_FastCopyClient` — C4 共享仓（客户端）：从共享仓快速复制文件**

![delphi _1467_FastCopyClient](demos/screenshots/delphi/_1467_FastCopyClient_screen.jpg)

**`_1474_BigBoxServer` — C4 大件投递箱（服务端）：接收大件分片并落盘**

![delphi _1474_BigBoxServer](demos/screenshots/delphi/_1474_BigBoxServer_screen.jpg)

**`_1475_BigBoxClient` — C4 大件投递箱（客户端）：上传大件并查看分片进度**

![delphi _1475_BigBoxClient](demos/screenshots/delphi/_1475_BigBoxClient_screen.jpg)

**`_1476_LogHubServer` — C4 日志汇聚台（服务端）：汇聚多来源日志**

![delphi _1476_LogHubServer](demos/screenshots/delphi/_1476_LogHubServer_screen.jpg)

**`_1477_LogHubClient` — C4 日志汇聚台（查看方）：连接 1476 查看日志**

![delphi _1477_LogHubClient](demos/screenshots/delphi/_1477_LogHubClient_screen.jpg)

**`_1478_ConfigHubServer` — C4 配置中心（服务端）：统一下发配置**

![delphi _1478_ConfigHubServer](demos/screenshots/delphi/_1478_ConfigHubServer_screen.jpg)

**`_1479_ConfigHubClient` — C4 配置中心（控制台）：修改并下发配置**

![delphi _1479_ConfigHubClient](demos/screenshots/delphi/_1479_ConfigHubClient_screen.jpg)

**`_1480_JobQueueServer` — C4 作业队列（服务端）：排队并调度作业**

![delphi _1480_JobQueueServer](demos/screenshots/delphi/_1480_JobQueueServer_screen.jpg)

**`_1481_JobQueueClient` — C4 作业队列（控制台）：提交与查看作业**

![delphi _1481_JobQueueClient](demos/screenshots/delphi/_1481_JobQueueClient_screen.jpg)

**`_1482_QuotaServer` — C4 限流配额（服务端）：按配额放行或拒绝**

![delphi _1482_QuotaServer](demos/screenshots/delphi/_1482_QuotaServer_screen.jpg)

**`_1483_QuotaClient` — C4 限流配额（控制台）：压测配额并查看结果**

![delphi _1483_QuotaClient](demos/screenshots/delphi/_1483_QuotaClient_screen.jpg)

**`_1484_ImageStation` — C4 镜像分发站（服务端）：分发镜像文件**

![delphi _1484_ImageStation](demos/screenshots/delphi/_1484_ImageStation_screen.jpg)

**`_1485_ImageClient` — C4 镜像分发站（下载端）：从 1484 下载镜像**

![delphi _1485_ImageClient](demos/screenshots/delphi/_1485_ImageClient_screen.jpg)

**`_1486_LeaseLockServer` — C4 租约锁（服务端）：发放与续期租约锁**

![delphi _1486_LeaseLockServer](demos/screenshots/delphi/_1486_LeaseLockServer_screen.jpg)

**`_1487_LeaseLockClient` — C4 租约锁（客户端）：申请、续租与释放锁**

![delphi _1487_LeaseLockClient](demos/screenshots/delphi/_1487_LeaseLockClient_screen.jpg)

**`_1488_DigestServer` — C4 并行摘要（服务端）：接收摘要任务并回传结果**

![delphi _1488_DigestServer](demos/screenshots/delphi/_1488_DigestServer_screen.jpg)

**`_1489_DigestClient` — C4 并行摘要（客户端）：提交摘要任务并核对**

![delphi _1489_DigestClient](demos/screenshots/delphi/_1489_DigestClient_screen.jpg)

**`_1490_SyncServer` — C4 增量同步（源端）：提供增量源**

![delphi _1490_SyncServer](demos/screenshots/delphi/_1490_SyncServer_screen.jpg)

**`_1491_SyncClient` — C4 增量同步（目标端）：从源端拉取并应用增量**

![delphi _1491_SyncClient](demos/screenshots/delphi/_1491_SyncClient_screen.jpg)

**`_1492_DualMain` — 双主线程演示：同一进程里在第二个主线程运行一整套 ZNet**

![delphi _1492_DualMain](demos/screenshots/delphi/_1492_DualMain_screen.jpg)

**`_1495_C4Templet` — C4 应用模板生成器：从注册表挑选类并生成可粘贴的模板代码**

![delphi _1495_C4Templet](demos/screenshots/delphi/_1495_C4Templet_screen.jpg)

**`_1497_FS3VaultServer` — C4 FS3 文件柜（服务端）：FS3 网盘存储服务**

![delphi _1497_FS3VaultServer](demos/screenshots/delphi/_1497_FS3VaultServer_screen.jpg)

**`_1498_FS3VaultClient` — C4 FS3 文件柜（客户端）：连接 1497 存取文件**

![delphi _1498_FS3VaultClient](demos/screenshots/delphi/_1498_FS3VaultClient_screen.jpg)

### Delphi · CrossScoket_Demo（16 张）

**`_1150_CrossSocketDemo` — CrossSocket 综合演示台：连接规模实验（Scale lab）**

![delphi _1150_CrossSocketDemo](demos/screenshots/delphi/_1150_CrossSocketDemo_screen.jpg)

**`_1151_CrossSocketEchoServer` — CrossSocket 回声服务器：独立进程接收并回显数据**

![delphi _1151_CrossSocketEchoServer](demos/screenshots/delphi/_1151_CrossSocketEchoServer_screen.jpg)

**`_1152_CrossSocketLoadClient` — CrossSocket 负载客户端：对回声服务施加连接与收发负载**

![delphi _1152_CrossSocketLoadClient](demos/screenshots/delphi/_1152_CrossSocketLoadClient_screen.jpg)

**`_1153_CrossSocketPayload` — 载荷吞吐实验：单进程自测 payload 吞吐**

![delphi _1153_CrossSocketPayload](demos/screenshots/delphi/_1153_CrossSocketPayload_screen.jpg)

**`_1154_CrossSocketReconnect` — 重连实验：服务端、客户端与强制断线在同一进程内完成**

![delphi _1154_CrossSocketReconnect](demos/screenshots/delphi/_1154_CrossSocketReconnect_screen.jpg)

**`_1155_CrossSocketLadder` — 阶梯加压实验：逐步提高目标连接数并观察服务端**

![delphi _1155_CrossSocketLadder](demos/screenshots/delphi/_1155_CrossSocketLadder_screen.jpg)

**`_1156_CrossSocketTeardown` — 拆除速度实验：拉起、保持、一次 CloseAll 并计时**

![delphi _1156_CrossSocketTeardown](demos/screenshots/delphi/_1156_CrossSocketTeardown_screen.jpg)

**`_1156_MobileProbe` — 移动端目标探测：窗口版探测**

![delphi _1156_MobileProbe](demos/screenshots/delphi/_1156_MobileProbe_screen.jpg)

**`_1157_CrossSocketHandleLeak` — 句柄与内存泄漏回归：建立、断开、循环检查**

![delphi _1157_CrossSocketHandleLeak](demos/screenshots/delphi/_1157_CrossSocketHandleLeak_screen.jpg)

**`_1158_CrossPlatformLeakBoard` — 跨平台泄漏看板：对比各平台连接与句柄回收**

![delphi _1158_CrossPlatformLeakBoard](demos/screenshots/delphi/_1158_CrossPlatformLeakBoard_screen.jpg)

**`_1159_CrossSocketIdleClose` — 空闲关闭实验：测量 CloseAll 到 Shutdown 的耗时**

![delphi _1159_CrossSocketIdleClose](demos/screenshots/delphi/_1159_CrossSocketIdleClose_screen.jpg)

**`_1160_CloseIdempotency` — 关闭幂等性：同一批空闲连接关闭两次**

![delphi _1160_CloseIdempotency](demos/screenshots/delphi/_1160_CloseIdempotency_screen.jpg)

**`_1161_PortRefill` — 端口回读：Listen(host, 0) 后读取系统分配的端口并重新绑定**

![delphi _1161_PortRefill](demos/screenshots/delphi/_1161_PortRefill_screen.jpg)

**`_1162_EngineLifecycle` — 引擎生命周期：验证 Engine := nil 是否真正销毁引擎**

![delphi _1162_EngineLifecycle](demos/screenshots/delphi/_1162_EngineLifecycle_screen.jpg)

**`_1163_CrossSocketRebuild` — 重建开销：全部断开再全部拉起的耗时**

![delphi _1163_CrossSocketRebuild](demos/screenshots/delphi/_1163_CrossSocketRebuild_screen.jpg)

**`_1164_CrossSocketIntegrity` — 完整性校验：固定模式发出、回显并逐字节比对**

![delphi _1164_CrossSocketIntegrity](demos/screenshots/delphi/_1164_CrossSocketIntegrity_screen.jpg)

### Lazarus · ZNet_Demo（96 张）

**`_1400_HelloServer` — ZNet 命令实验台（服务端）：监听 9820，注册回声、通知、流数据、快照等六类命令并在日志中展示收发**

![lazarus _1400_HelloServer](demos/screenshots/lazarus/_1400_HelloServer_screen.jpg)

**`_1400_ZNetSuite` — ZNet 套件演示：用一个普通窗口串起命令、流、文件、会话等基础能力**

![lazarus _1400_ZNetSuite](demos/screenshots/lazarus/_1400_ZNetSuite_screen.jpg)

**`_1401_HelloClient` — ZNet 命令实验台（客户端）：连接 9820 服务端，逐项发送六类命令并显示往返结果**

![lazarus _1401_HelloClient](demos/screenshots/lazarus/_1401_HelloClient_screen.jpg)

**`_1402_FileServer` — 双隧道文件服务（服务端）：控制通道与文件通道分离，从共享目录提供文件下载**

![lazarus _1402_FileServer](demos/screenshots/lazarus/_1402_FileServer_screen.jpg)

**`_1403_FileClient` — 双隧道文件服务（客户端）：通过双隧道从 1402 服务端拉取文件并显示进度**

![lazarus _1403_FileClient](demos/screenshots/lazarus/_1403_FileClient_screen.jpg)

**`_1404_ChunkServer` — 大流分片监视台（服务端）：接收大块流数据并按分片统计到达情况**

![lazarus _1404_ChunkServer](demos/screenshots/lazarus/_1404_ChunkServer_screen.jpg)

**`_1405_ChunkClient` — 大流分片监视台（客户端）：向 1404 服务端分片发送大块流并观察发送节奏**

![lazarus _1405_ChunkClient](demos/screenshots/lazarus/_1405_ChunkClient_screen.jpg)

**`_1406_RadioServer` — 广播台（服务端）：向多个在线客户端广播消息并统计送达**

![lazarus _1406_RadioServer](demos/screenshots/lazarus/_1406_RadioServer_screen.jpg)

**`_1407_RadioClient` — 广播台（客户端）：连接 1406 服务端接收广播消息**

![lazarus _1407_RadioClient](demos/screenshots/lazarus/_1407_RadioClient_screen.jpg)

**`_1408_CodecServer` — 结构化字段编解码台（服务端）：用 Z.DFE 编解码结构化字段并回显**

![lazarus _1408_CodecServer](demos/screenshots/lazarus/_1408_CodecServer_screen.jpg)

**`_1409_CodecClient` — 结构化字段编解码台（客户端）：组装结构化字段发往 1408 并显示解码结果**

![lazarus _1409_CodecClient](demos/screenshots/lazarus/_1409_CodecClient_screen.jpg)

**`_1410_BenchServer` — 延迟压测台（服务端）：接收请求并回应，统计往返延迟**

![lazarus _1410_BenchServer](demos/screenshots/lazarus/_1410_BenchServer_screen.jpg)

**`_1411_BenchClient` — 延迟压测台（客户端）：向 1410 连续发包测量延迟分布**

![lazarus _1411_BenchClient](demos/screenshots/lazarus/_1411_BenchClient_screen.jpg)

**`_1412_BufferServer` — 完整缓冲台（服务端）：演示 CompleteBuffer 整包接收模式**

![lazarus _1412_BufferServer](demos/screenshots/lazarus/_1412_BufferServer_screen.jpg)

**`_1413_BufferClient` — 完整缓冲台（客户端）：向 1412 发送完整缓冲区并检查回执**

![lazarus _1413_BufferClient](demos/screenshots/lazarus/_1413_BufferClient_screen.jpg)

**`_1414_SessionServer` — 多会话定向台（服务端）：管理多个会话并按目标定向投递消息**

![lazarus _1414_SessionServer](demos/screenshots/lazarus/_1414_SessionServer_screen.jpg)

**`_1415_SessionClient` — 多会话定向台（客户端）：建立多会话并验证定向消息**

![lazarus _1415_SessionClient](demos/screenshots/lazarus/_1415_SessionClient_screen.jpg)

**`_1416_StreamServer` — 遥测订阅台（服务端）：按订阅向客户端推送遥测流**

![lazarus _1416_StreamServer](demos/screenshots/lazarus/_1416_StreamServer_screen.jpg)

**`_1417_StreamClient` — 遥测订阅台（客户端）：订阅并接收 1416 推送的遥测数据**

![lazarus _1417_StreamClient](demos/screenshots/lazarus/_1417_StreamClient_screen.jpg)

**`_1418_PushServer` — 服务端推送台（服务端）：主动向客户端推送消息**

![lazarus _1418_PushServer](demos/screenshots/lazarus/_1418_PushServer_screen.jpg)

**`_1419_PushClient` — 服务端推送台（客户端）：连接 1418 接收服务端主动推送**

![lazarus _1419_PushClient](demos/screenshots/lazarus/_1419_PushClient_screen.jpg)

**`_1420_StableServer` — 断线保持台（服务端）：演示会话保持与断线后的状态恢复**

![lazarus _1420_StableServer](demos/screenshots/lazarus/_1420_StableServer_screen.jpg)

**`_1421_StableClient` — 断线保持台（客户端）：模拟断开重连并验证会话保持**

![lazarus _1421_StableClient](demos/screenshots/lazarus/_1421_StableClient_screen.jpg)

**`_1422_C4Server` — ZNet C4 服务台（服务端）：启动 C4 服务宿主并注册服务**

![lazarus _1422_C4Server](demos/screenshots/lazarus/_1422_C4Server_screen.jpg)

**`_1423_C4Client` — C4 客户端控制台：连接 C4 服务、查看服务列表并调用**

![lazarus _1423_C4Client](demos/screenshots/lazarus/_1423_C4Client_screen.jpg)

**`_1424_PoolServer` — C4 服务池（服务端）：多个 C4 服务组成服务池对外提供**

![lazarus _1424_PoolServer](demos/screenshots/lazarus/_1424_PoolServer_screen.jpg)

**`_1425_PoolClient` — 服务池客户端：从 C4 服务池中选择并调用服务**

![lazarus _1425_PoolClient](demos/screenshots/lazarus/_1425_PoolClient_screen.jpg)

**`_1426_NatServer` — XNAT 内网穿透（公网侧）：公网会合点，转发内网侧连接**

![lazarus _1426_NatServer](demos/screenshots/lazarus/_1426_NatServer_screen.jpg)

**`_1427_NatClient` — XNAT 内网穿透（内网侧）：把内网服务映射到公网侧**

![lazarus _1427_NatClient](demos/screenshots/lazarus/_1427_NatClient_screen.jpg)

**`_1428_C4NatServer` — ZNet 内网命令网关（公网侧）：通过 XNAT 把 C4 命令转发到内网**

![lazarus _1428_C4NatServer](demos/screenshots/lazarus/_1428_C4NatServer_screen.jpg)

**`_1429_C4NatClient` — 内网命令网关（内网侧）：在内网执行公网侧转发的 C4 命令**

![lazarus _1429_C4NatClient](demos/screenshots/lazarus/_1429_C4NatClient_screen.jpg)

**`_1430_JobServer` — 远程任务队列（工作端）：接收并执行派发的远程任务**

![lazarus _1430_JobServer](demos/screenshots/lazarus/_1430_JobServer_screen.jpg)

**`_1431_JobClient` — 远程任务队列（派活端）：向工作端派发任务并回收结果**

![lazarus _1431_JobClient](demos/screenshots/lazarus/_1431_JobClient_screen.jpg)

**`_1432_MetricServer` — C4 指标台（服务端）：上报与汇总运行指标**

![lazarus _1432_MetricServer](demos/screenshots/lazarus/_1432_MetricServer_screen.jpg)

**`_1433_MetricClient` — C4 指标台（客户端）：连接 1432 上报并查看指标**

![lazarus _1433_MetricClient](demos/screenshots/lazarus/_1433_MetricClient_screen.jpg)

**`_1434_AlertServer` — C4 告警台（服务端）：接收与分发告警**

![lazarus _1434_AlertServer](demos/screenshots/lazarus/_1434_AlertServer_screen.jpg)

**`_1435_AlertClient` — C4 告警台（客户端）：向 1434 发送并查看告警**

![lazarus _1435_AlertClient](demos/screenshots/lazarus/_1435_AlertClient_screen.jpg)

**`_1436_PresenceServer` — C4 在线名录（服务端）：维护在线成员名单**

![lazarus _1436_PresenceServer](demos/screenshots/lazarus/_1436_PresenceServer_screen.jpg)

**`_1437_PresenceClient` — C4 在线名录（客户端）：登记在线并查看名录**

![lazarus _1437_PresenceClient](demos/screenshots/lazarus/_1437_PresenceClient_screen.jpg)

**`_1438_WatchServer` — C4 水位看门狗（服务端）：监控阈值水位并记录触发**

![lazarus _1438_WatchServer](demos/screenshots/lazarus/_1438_WatchServer_screen.jpg)

**`_1439_WatchClient` — C4 水位看门狗（客户端）：连接 1438 查看水位与触发记录**

![lazarus _1439_WatchClient](demos/screenshots/lazarus/_1439_WatchClient_screen.jpg)

**`_1440_AuditServer` — C4 巡检报告站（服务端）：接收巡检结果并生成报告**

![lazarus _1440_AuditServer](demos/screenshots/lazarus/_1440_AuditServer_screen.jpg)

**`_1441_AuditClient` — C4 巡检报告站（客户端）：提交巡检项并查看报告**

![lazarus _1441_AuditClient](demos/screenshots/lazarus/_1441_AuditClient_screen.jpg)

**`_1442_RandServer` — C4 取号机（服务端）：发放递增号码**

![lazarus _1442_RandServer](demos/screenshots/lazarus/_1442_RandServer_screen.jpg)

**`_1443_RandClient` — C4 取号机（客户端）：向 1442 取号并核对**

![lazarus _1443_RandClient](demos/screenshots/lazarus/_1443_RandClient_screen.jpg)

**`_1444_ConfServer` — C4 配置中心（服务端）：集中保存配置并下发**

![lazarus _1444_ConfServer](demos/screenshots/lazarus/_1444_ConfServer_screen.jpg)

**`_1445_ConfClient` — C4 配置中心（客户端）：读取与更新配置**

![lazarus _1445_ConfClient](demos/screenshots/lazarus/_1445_ConfClient_screen.jpg)

**`_1446_AliasServer` — C4 名字簿（服务端）：维护名称到地址的映射**

![lazarus _1446_AliasServer](demos/screenshots/lazarus/_1446_AliasServer_screen.jpg)

**`_1447_AliasClient` — C4 名字簿（客户端）：注册与查询名字**

![lazarus _1447_AliasClient](demos/screenshots/lazarus/_1447_AliasClient_screen.jpg)

**`_1448_KVServer` — C4 小数据仓（服务端）：提供键值存取**

![lazarus _1448_KVServer](demos/screenshots/lazarus/_1448_KVServer_screen.jpg)

**`_1449_KVClient` — C4 小数据仓（客户端）：读写键值并查看结果**

![lazarus _1449_KVClient](demos/screenshots/lazarus/_1449_KVClient_screen.jpg)

**`_1450_LogServer` — C4 日志池（服务端）：汇聚客户端日志**

![lazarus _1450_LogServer](demos/screenshots/lazarus/_1450_LogServer_screen.jpg)

**`_1451_LogClient` — C4 日志池（客户端）：向 1450 写入日志**

![lazarus _1451_LogClient](demos/screenshots/lazarus/_1451_LogClient_screen.jpg)

**`_1452_AccServer` — C4 账号台（服务端）：账号注册与校验**

![lazarus _1452_AccServer](demos/screenshots/lazarus/_1452_AccServer_screen.jpg)

**`_1453_AccClient` — C4 账号台（客户端）：注册、登录与查看账号状态**

![lazarus _1453_AccClient](demos/screenshots/lazarus/_1453_AccClient_screen.jpg)

**`_1454_DirServer` — C4 服务目录（服务端）：发布与查询服务目录**

![lazarus _1454_DirServer](demos/screenshots/lazarus/_1454_DirServer_screen.jpg)

**`_1455_DirClient` — C4 服务目录（客户端）：浏览服务目录**

![lazarus _1455_DirClient](demos/screenshots/lazarus/_1455_DirClient_screen.jpg)

**`_1456_ChestServer` — C4 文件柜（服务端）：保存与取出文件**

![lazarus _1456_ChestServer](demos/screenshots/lazarus/_1456_ChestServer_screen.jpg)

**`_1457_ChestClient` — C4 文件柜（客户端）：上传、下载与浏览文件**

![lazarus _1457_ChestClient](demos/screenshots/lazarus/_1457_ChestClient_screen.jpg)

**`_1458_GateServer` — C4 门禁台（服务端）：校验口令并放行**

![lazarus _1458_GateServer](demos/screenshots/lazarus/_1458_GateServer_screen.jpg)

**`_1459_GateClient` — C4 门禁台（客户端）：申请通行并查看鉴权结果**

![lazarus _1459_GateClient](demos/screenshots/lazarus/_1459_GateClient_screen.jpg)

**`_1460_SweepServer` — C4 柜子清理台（服务端）：按策略清理文件柜**

![lazarus _1460_SweepServer](demos/screenshots/lazarus/_1460_SweepServer_screen.jpg)

**`_1461_SweepClient` — C4 柜子清理台（客户端）：发起清理并查看统计**

![lazarus _1461_SweepClient](demos/screenshots/lazarus/_1461_SweepClient_screen.jpg)

**`_1462_SweepStaffServer` — C4 人员清理台（服务端）：清理过期人员记录**

![lazarus _1462_SweepStaffServer](demos/screenshots/lazarus/_1462_SweepStaffServer_screen.jpg)

**`_1463_SweepStaffClient` — C4 人员清理台（客户端）：触发人员清理并查看结果**

![lazarus _1463_SweepStaffClient](demos/screenshots/lazarus/_1463_SweepStaffClient_screen.jpg)

**`_1464_TransitServer` — C4 中转站（服务端）：作为中转缓存转发数据**

![lazarus _1464_TransitServer](demos/screenshots/lazarus/_1464_TransitServer_screen.jpg)

**`_1465_TransitClient` — C4 中转站（客户端）：经 1464 中转收发**

![lazarus _1465_TransitClient](demos/screenshots/lazarus/_1465_TransitClient_screen.jpg)

**`_1466_FastCopyServer` — C4 共享仓（服务端）：共享文件源，支持快速复制**

![lazarus _1466_FastCopyServer](demos/screenshots/lazarus/_1466_FastCopyServer_screen.jpg)

**`_1467_FastCopyClient` — C4 共享仓（客户端）：从共享仓快速复制文件**

![lazarus _1467_FastCopyClient](demos/screenshots/lazarus/_1467_FastCopyClient_screen.jpg)

**`_1474_BigBoxServer` — C4 大件投递箱（服务端）：接收大件分片并落盘**

![lazarus _1474_BigBoxServer](demos/screenshots/lazarus/_1474_BigBoxServer_screen.jpg)

**`_1475_BigBoxClient` — C4 大件投递箱（客户端）：上传大件并查看分片进度**

![lazarus _1475_BigBoxClient](demos/screenshots/lazarus/_1475_BigBoxClient_screen.jpg)

**`_1476_LogHubServer` — C4 日志汇聚台（服务端）：汇聚多来源日志**

![lazarus _1476_LogHubServer](demos/screenshots/lazarus/_1476_LogHubServer_screen.jpg)

**`_1477_LogHubClient` — C4 日志汇聚台（查看方）：连接 1476 查看日志**

![lazarus _1477_LogHubClient](demos/screenshots/lazarus/_1477_LogHubClient_screen.jpg)

**`_1478_ConfigHubServer` — C4 配置中心（服务端）：统一下发配置**

![lazarus _1478_ConfigHubServer](demos/screenshots/lazarus/_1478_ConfigHubServer_screen.jpg)

**`_1479_ConfigHubClient` — C4 配置中心（控制台）：修改并下发配置**

![lazarus _1479_ConfigHubClient](demos/screenshots/lazarus/_1479_ConfigHubClient_screen.jpg)

**`_1480_JobQueueServer` — C4 作业队列（服务端）：排队并调度作业**

![lazarus _1480_JobQueueServer](demos/screenshots/lazarus/_1480_JobQueueServer_screen.jpg)

**`_1481_JobQueueClient` — C4 作业队列（控制台）：提交与查看作业**

![lazarus _1481_JobQueueClient](demos/screenshots/lazarus/_1481_JobQueueClient_screen.jpg)

**`_1482_QuotaServer` — C4 限流配额（服务端）：按配额放行或拒绝**

![lazarus _1482_QuotaServer](demos/screenshots/lazarus/_1482_QuotaServer_screen.jpg)

**`_1483_QuotaClient` — C4 限流配额（控制台）：压测配额并查看结果**

![lazarus _1483_QuotaClient](demos/screenshots/lazarus/_1483_QuotaClient_screen.jpg)

**`_1484_ImageStation` — C4 镜像分发站（服务端）：分发镜像文件**

![lazarus _1484_ImageStation](demos/screenshots/lazarus/_1484_ImageStation_screen.jpg)

**`_1485_ImageClient` — C4 镜像分发站（下载端）：从 1484 下载镜像**

![lazarus _1485_ImageClient](demos/screenshots/lazarus/_1485_ImageClient_screen.jpg)

**`_1486_LeaseLockServer` — C4 租约锁（服务端）：发放与续期租约锁**

![lazarus _1486_LeaseLockServer](demos/screenshots/lazarus/_1486_LeaseLockServer_screen.jpg)

**`_1487_LeaseLockClient` — C4 租约锁（客户端）：申请、续租与释放锁**

![lazarus _1487_LeaseLockClient](demos/screenshots/lazarus/_1487_LeaseLockClient_screen.jpg)

**`_1488_DigestServer` — C4 并行摘要（服务端）：接收摘要任务并回传结果**

![lazarus _1488_DigestServer](demos/screenshots/lazarus/_1488_DigestServer_screen.jpg)

**`_1488_ParallelDigest` — 摘要核心校验台：验证并行摘要的七条不变量**

![lazarus _1488_ParallelDigest](demos/screenshots/lazarus/_1488_ParallelDigest_screen.jpg)

**`_1489_DigestClient` — C4 并行摘要（客户端）：提交摘要任务并核对**

![lazarus _1489_DigestClient](demos/screenshots/lazarus/_1489_DigestClient_screen.jpg)

**`_1490_SyncCore` — 增量补丁台：计划、落盘、再校验增量补丁流程**

![lazarus _1490_SyncCore](demos/screenshots/lazarus/_1490_SyncCore_screen.jpg)

**`_1490_SyncServer` — C4 增量同步（源端）：提供增量源**

![lazarus _1490_SyncServer](demos/screenshots/lazarus/_1490_SyncServer_screen.jpg)

**`_1491_SyncClient` — C4 增量同步（目标端）：从源端拉取并应用增量**

![lazarus _1491_SyncClient](demos/screenshots/lazarus/_1491_SyncClient_screen.jpg)

**`_1492_DualMain` — 双主线程演示：同一进程里在第二个主线程运行一整套 ZNet**

![lazarus _1492_DualMain](demos/screenshots/lazarus/_1492_DualMain_screen.jpg)

**`_1493_CrossSocketLab` — 传输实验台：连接负载服务端与回环探针合在一个窗口**

![lazarus _1493_CrossSocketLab](demos/screenshots/lazarus/_1493_CrossSocketLab_screen.jpg)

**`_1494_LinkTest` — 链接自检：最小可启动工程，验证 ZNet 链接与窗体启动**

![lazarus _1494_LinkTest](demos/screenshots/lazarus/_1494_LinkTest_screen.jpg)

**`_1495_C4Templet` — C4 应用模板生成器：从注册表挑选类并生成可粘贴的模板代码**

![lazarus _1495_C4Templet](demos/screenshots/lazarus/_1495_C4Templet_screen.jpg)

**`_1496_NetProbe` — 同进程回环探针：握手后验证 stream 命令双向收发**

![lazarus _1496_NetProbe](demos/screenshots/lazarus/_1496_NetProbe_screen.jpg)

**`_1497_FS3VaultServer` — C4 FS3 文件柜（服务端）：FS3 网盘存储服务**

![lazarus _1497_FS3VaultServer](demos/screenshots/lazarus/_1497_FS3VaultServer_screen.jpg)

**`_1498_FS3VaultClient` — C4 FS3 文件柜（客户端）：连接 1497 存取文件**

![lazarus _1498_FS3VaultClient](demos/screenshots/lazarus/_1498_FS3VaultClient_screen.jpg)

### Lazarus · CrossScoket_Demo（16 张）

**`_1150_CrossSocketDemo` — CrossSocket 综合演示台：连接规模实验（Scale lab）**

![lazarus _1150_CrossSocketDemo](demos/screenshots/lazarus/_1150_CrossSocketDemo_screen.jpg)

**`_1151_CrossSocketEchoServer` — CrossSocket 回声服务器：独立进程接收并回显数据**

![lazarus _1151_CrossSocketEchoServer](demos/screenshots/lazarus/_1151_CrossSocketEchoServer_screen.jpg)

**`_1152_CrossSocketLoadClient` — CrossSocket 负载客户端：对回声服务施加连接与收发负载**

![lazarus _1152_CrossSocketLoadClient](demos/screenshots/lazarus/_1152_CrossSocketLoadClient_screen.jpg)

**`_1153_CrossSocketPayload` — 载荷吞吐实验：单进程自测 payload 吞吐**

![lazarus _1153_CrossSocketPayload](demos/screenshots/lazarus/_1153_CrossSocketPayload_screen.jpg)

**`_1154_CrossSocketReconnect` — 重连实验：服务端、客户端与强制断线在同一进程内完成**

![lazarus _1154_CrossSocketReconnect](demos/screenshots/lazarus/_1154_CrossSocketReconnect_screen.jpg)

**`_1155_CrossSocketLadder` — 阶梯加压实验：逐步提高目标连接数并观察服务端**

![lazarus _1155_CrossSocketLadder](demos/screenshots/lazarus/_1155_CrossSocketLadder_screen.jpg)

**`_1156_CrossSocketTeardown` — 拆除速度实验：拉起、保持、一次 CloseAll 并计时**

![lazarus _1156_CrossSocketTeardown](demos/screenshots/lazarus/_1156_CrossSocketTeardown_screen.jpg)

**`_1156_MobileProbe` — 移动端目标探测：窗口版探测**

![lazarus _1156_MobileProbe](demos/screenshots/lazarus/_1156_MobileProbe_screen.jpg)

**`_1157_CrossSocketHandleLeak` — 句柄与内存泄漏回归：建立、断开、循环检查**

![lazarus _1157_CrossSocketHandleLeak](demos/screenshots/lazarus/_1157_CrossSocketHandleLeak_screen.jpg)

**`_1158_CrossPlatformLeakBoard` — 跨平台泄漏看板：对比各平台连接与句柄回收**

![lazarus _1158_CrossPlatformLeakBoard](demos/screenshots/lazarus/_1158_CrossPlatformLeakBoard_screen.jpg)

**`_1159_CrossSocketIdleClose` — 空闲关闭实验：测量 CloseAll 到 Shutdown 的耗时**

![lazarus _1159_CrossSocketIdleClose](demos/screenshots/lazarus/_1159_CrossSocketIdleClose_screen.jpg)

**`_1160_CloseIdempotency` — 关闭幂等性：同一批空闲连接关闭两次**

![lazarus _1160_CloseIdempotency](demos/screenshots/lazarus/_1160_CloseIdempotency_screen.jpg)

**`_1161_PortRefill` — 端口回读：Listen(host, 0) 后读取系统分配的端口并重新绑定**

![lazarus _1161_PortRefill](demos/screenshots/lazarus/_1161_PortRefill_screen.jpg)

**`_1162_EngineLifecycle` — 引擎生命周期：验证 Engine := nil 是否真正销毁引擎**

![lazarus _1162_EngineLifecycle](demos/screenshots/lazarus/_1162_EngineLifecycle_screen.jpg)

**`_1163_CrossSocketRebuild` — 重建开销：全部断开再全部拉起的耗时**

![lazarus _1163_CrossSocketRebuild](demos/screenshots/lazarus/_1163_CrossSocketRebuild_screen.jpg)

**`_1164_CrossSocketIntegrity` — 完整性校验：固定模式发出、回显并逐字节比对**

![lazarus _1164_CrossSocketIntegrity](demos/screenshots/lazarus/_1164_CrossSocketIntegrity_screen.jpg)

---

## 关于作者

**老张（QQ: 600585）** — 独立开发者（PassByYou888），长期维护 Z 系开源项目。项目与反馈：<https://github.com/PassByYou888>。
