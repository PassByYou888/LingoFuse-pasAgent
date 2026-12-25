# 06 内核运行时（Z.Core 与编译开关）

这一篇合并旧 ZNet 的《内核库启动流程》《zDefine 过程定义详解》《锁的复用》《Soft Synchronize》《双主线程》
《CPS / TCompute》《Z.FragmentBuffer / TOpCode_NonLinear》《MT19937》《TCadencer》《周边库》等文档结论，
并按 V2 的替换版 `Z.Define.inc` 重新校对。

## 1. Z.Core 启动流程（单元初始化）

`uses Z.Core` 后，单元 `initialization` 段按固定顺序完成进程级初始化：

1. **平台与模式**：`Z.Define.inc` 判定编译器（Delphi / FPC）、平台（Windows / Linux / BSD / macOS）、
   字节序、`CPUX64` 等自定义符号；
2. **分配器与内存**：初始化 `Z.FragmentBuffer` 的分片池（随后网络层与存储层的小对象分配都走它）；
3. **时间与例行器**：启动高精度计时基准（`GetTimeTick` / QPC / `clock_gettime`），初始化 `TCadencer`；
4. **随机源**：初始化 MT19937（每线程独立状态）；
5. **线程池 / 调度器**：创建全局任务队列与工作线程（`TCompute` / `TThreadPool`），供网络会话、ZDB2、C4 任务复用；
6. **状态输出**：初始化 `Z.Status` 的控制台/日志钩子。

对应的清理在 `finalization` 段。结论：**不要自己重复初始化或强制卸载 Z.Core**；写库/组件时通过
`TCompute` 投任务，而不是每次 `Create` 一个线程。

## 2. Z.Define.inc：V2 的编译开关（重点）

### 2.1 为什么要换 define

母体根目录的 `<core-lib>\Z.Define.inc`（19,198 字节，682 行）是**开发期遗留**：里面还带着旧一代多种网络接口的开关
（`PhysicsIO_On_ICS`、`PhysicsIO_On_ICS9`、`PhysicsIO_On_DIOCP`、`PhysicsIO_On_Synapse`、旧的
`PhysicsIO_On_CrossSocket` 等）。在 ZNetV2 里这些接口**全部废弃**，唯一网络接口是 CrossSocket-FPC，
所以构建 V2 时必须使用 CodeBuilder 工具目录里的替代版：

```
<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc   （14,290 字节，454 条指令）
```

替代版相对母体做的事：

| 开关 / 内容 | 母体 `<core-lib>`\Z.Define.inc | ReplaceCode 替换版 |
| --- | --- | --- |
| `PhysicsIO_On_FPC_CrossSocket` | 有 | **有（唯一网络接口）** |
| `PhysicsIO_On_ICS` | 有（旧接口） | **已删除** |
| `PhysicsIO_On_ICS9` | 有（旧接口） | **已删除** |
| `PhysicsIO_On_DIOCP` | 有（旧接口） | **已删除** |
| `PhysicsIO_On_Synapse` | 有（旧接口） | **已删除** |
| `PhysicsIO_On_CrossSocket`（旧 CrossSocket，非 FPC 版） | 有（旧接口） | **已删除** |
| 平台/字节序/优化/调试等通用指令 | 有 | 保留（行尾开发注释被 CodeBuilder 的 `Strip_Include_Notes=True` 清掉） |

> 替换版正文里还残留 1 处非目标平台的旧条件分支符号 `PhysicsIO_On_Indy`（文本残留，不在 Windows/Linux/BSD
> 的编译路径上）。V2 不支持 Indy，实际生效的网络接口只有 `PhysicsIO_On_FPC_CrossSocket`；自检标准是
> “ICS / ICS9 / DIOCP / Synapse / 旧 CrossSocket 开关为 0，且 `PhysicsIO_On_FPC_CrossSocket` 存在”。

配套的 `<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Net.PhysicsIO.pas` 是统一门面：

```pascal
uses Z.FP.Net.Server.CrossSocket, Z.FP.Net.Client.CrossSocket;
type
  TPhysicsServer = TZNet_Server_FP_CrossSocket;
  TPhysicsClient = TZNet_Client_FP_CrossSocket;
  TPhysicsService = TPhysicsServer;
  TZService = TPhysicsServer;
  TPhysicsTunnel = TPhysicsClient;
  TZClient = TPhysicsClient;
  TZTunnel = TPhysicsClient;
```

也就是说：**不要自己去认驱动、也不要尝试打开旧接口开关**——V2 只有 CrossSocket-FPC，门面已经把类型固定了。
旧代码/旧文档里出现的多接口并列不是“可选项”，是已废弃的历史。

### 2.2 通用编译开关一览

| 类别 | 指令 | 说明 |
| --- | --- | --- |
| 模式 | `{$MODE delphi}` | FPC 下由 `Z.Define.inc` 根据 `FPC_DELPHI_MODE` 自动设置（FPC 单元/程序首行加 `{$DEFINE FPC_DELPHI_MODE}`） |
| 模式开关 | `AdvancedRecords`、`NestedProcVars`、`NESTEDCOMMENTS`、`COPERATORS OFF`、`GOTO ON`、`INLINE ON`、`MACRO ON`、`IEEEERRORS OFF`、`NOTES OFF` | FPC 侧的语法兼容与性能设置 |
| 记录布局 | `{$packrecords c}` | 所有与网络/磁盘交互的记录按 C 对齐 |
| 字节序 | `LITTLE_ENDIAN` / `BIG_ENDIAN` | 由 `FPC_BIG_ENDIAN` 自动判定 |
| 平台 | `WINDOWS`、`LINUX`、`ANDROID`、`IOS`、`OSX`、`BSD`、`DARWIN`、`POSIX`、`IOSX`、`FMX`、`LCL`、`CONSOLE` | 由编译器/项目定义提供 |
| 架构 | `CPUX64`、`CPUX86`、`CPUX86_64`、`CPUI386` | 位数与寄存器宽度 |
| 功能 | `Z_Define_MakeDefine`、`Z_Define_Support_ZNet`、`Z_Define_Support_ZDB2`、`Z_Define_Support_ZNet_C4`、`Z_Define_Support_C4_Template` | V2 中用功能开关裁剪编译面 |
| 网络 | `PhysicsIO_On_FPC_CrossSocket` | **V2 唯一网络接口**（旧接口开关已从替换版删除） |
| UI 相关 | `LCL` / `FMX` / `CONSOLE` | 控制台 Demo 与窗体 Demo 的差异点 |

## 3. 线程模型与调度

- **主线程**：负责 UI/控制台输入、定时事件投递；不跑网络 IO。
- **双主线程（旧文概念）**：部分场景下把“网络收发的驱动”和“业务主循环”拆成两个并列主循环，避免互相阻塞；
  V2 中由 CrossSocket 的 IO 线程 + `Z.Core` 主线程自然承担。
- **工作线程池（`TCompute` / 线程池）**：`TCompute` 把匿名过程/方法投递到全局池执行，支持
  - `TCompute.Post(...)`（异步投递）；
  - `TCompute.Synchronize(...)` / `Soft Synchronize`（把动作切回主线程执行，内部用队列而不是 `Synchronize` 的阻塞等待，避免死锁）；
  - `TCompute.Background(...)` 等后台任务入口。
- **调度节拍（CPS，Calls Per Second / 周期调度）**：`TCadencer` 提供周期回调，适合心跳、超时检查、UI 刷新；
  周期任务要短，重任务丢给池。
- **线程局部存储**：随机数状态、异常处理上下文、日志缓冲都是线程局部的；自定义线程用 `TZThread` 派生可继承线程名与异常钩子。

## 4. 锁与同步原语

`Z.Core` 提供一组轻量同步对象（按开销从小到大）：

| 原语 | 适用场景 |
| --- | --- |
| `TZCritical` | 进程内互斥，最常用；短临界区用它 |
| `TZMaxCritical` / 自旋临界区 | 极短、高频竞争（如队列指针） |
| 读写锁（`TZReadWriteLock` 语义） | 读多写少的表/索引 |
| 信号量 / 事件 | 一次请求-应答的等待（网络同步命令内部用） |
| 原子操作 | 计数器、状态位（`AtomicIncrement` 等包装） |

**锁的复用**（旧文重点）：不要把“一把大锁”锁住整个业务；按对象/表/会话分锁；锁内只做内存操作，
不要在持锁时调用网络发送或磁盘 IO。所有锁都支持命名与调试统计，可在 `Z.Status` 中看死锁/竞争指标。

## 5. 内存与数据结构

- **`Z.FragmentBuffer`**：定长分片池，小块内存按档位（32/64/…/4096 字节）分片分配，减少频繁
  `GetMem/FreeMem` 的堆碎片；ZDB2 与网络收发缓冲基于它；
- **列表/字典**：`Z.Core` 内置轻量 `TZObjectList`、`TZHash`/`TDictionary` 风格容器，支持自定义哈希与比较器；
  大表场景优先用 ZDB2 的索引，不要用 Pascal 对象数组硬扛；
- **`TOpCode_NonLinear`**：旧文提到的非线性操作码/指令流模型——把一组“取数/运算/跳转”编码成字节流顺序解释，
  用于可配置的数据处理/脚本化管线；V2 中仍在 `Z.Core`/脚本引擎相关单元里保留；
- **`Z.Number`**：高精度数值/大数计算；
- **`Z.MemoryRaster`**：内存光栅（像素矩阵），支持缩放、裁剪、混合、编码（BMP/PNG 等）；
- **`Z.Line2D.Templet` / 运动库**：2D 线段模板与运动插值，用于图形/仿真；
- **数据发行包**：把“数据 + 描述 + 校验”打成一个可分发包的结构（用于资源/知识/模型分发）。

## 6. 时间、随机与统计

- **高精度时间**：`GetTimeTick`（毫秒）、`GetTimeTick64`（微秒/高分辨率，Windows 下 QPC，Linux 下 `clock_gettime`）；
- **`TCadencer`**：按固定周期触发 `OnCadencer` 回调，支持暂停/恢复/改周期；不要在里面做慢操作；
- **MT19937**：每线程一个状态，`Random32` / 区间随机 / 高斯分布；种子来源 `GetTimeTick` + 进程 ID + 计数器；
- **`Z.Status`**：统一的运行时状态输出（CPU、内存、线程、队列长度、网络收发字节等），Console 与 GUI 输出适配器；
- **`Z.Notify`**：命令与通知编号、`TZNotify` 结构化参数序列化（网络层握手的载体）。

## 7. 异常与调试

- 线程内异常默认由 `Z.Core` 的异常钩子接住并写入状态日志，不会静默吞掉；
- `Z.Status` 的 `Console` 级别可在调试期打开详细日志，发布版关闭；
- 内存越界/重复释放问题可在 FPC 下加 `-gh -gl`（Heaptrc + 行号）定位；
- 所有 Demo 的控制台输出都走 `Z.Status`，排查时先看它打印的连接/线程/队列信息。

## 8. 使用提醒

1. 单元顺序：程序首行 `{$DEFINE FPC_DELPHI_MODE}`（FPC），第一个业务单元 `uses Z.Core` 即可，不要手动反复初始化；
2. `Z.Define.inc` 只能使用仓库 `source\Z.Define.inc`（来自 ReplaceCode 替换版），**不要覆盖成母体 `<core-lib>\Z.Define.inc`**；
3. 不要在 `TCompute` 工作线程里直接摸 UI 控件，用 `Soft Synchronize`；
4. 周期回调（Cadencer）里只做“判断 + 投递”，不做“等待 + 阻塞”；
5. 线程数不是越多越好：IO 线程由 CrossSocket 管理，业务线程池按 CPU 核数 × 1～2 配置即可。