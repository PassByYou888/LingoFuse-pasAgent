# 03 网络内核（Z.Net）

## 1. 分层：唯一物理接口 CrossSocket-FPC

```mermaid
flowchart TD
    A["业务层：TZNet_Server / TZNet_Client 派生的 Service、C4 应用"]
    B["Z.Net 协议层：命令队列、双通道、认证/加密、序列包、p2pVM"]
    C["Z.Net.PhysicsIO（统一门面，唯一对外物理 IO 入口）<br/>TPhysicsServer = TZNet_Server_FP_CrossSocket<br/>TPhysicsClient = TZNet_Client_FP_CrossSocket"]
    D["Z.FP.Net.Server.CrossSocket / Z.FP.Net.Client.CrossSocket<br/>Windows: IOCP · Linux: epoll · BSD/macOS: kqueue"]
    A --> B --> C --> D
```

**ZNetV2 只有这一个网络接口。** 旧 ZNet 并存的 ICS / ICS9 / DIOCP / Indy / Synapse / 旧版 CrossSocket
全部废弃，不再作为编译选项存在（替换版 `Z.Define.inc` 已删除这些开关）。旧代码中出现
`Z.Net.Server.Synapse`、`Z.Net.Client.Synapse`、`TZNet_Server_Synapse`、`TZNet_Client_Synapse` 之类标识时，
迁移动作只有一个：改成 `Z.Net.PhysicsIO` + `TPhysicsServer` / `TPhysicsClient`。

为什么能统一：CrossSocket-FPC 在 Windows 用 IOCP、Linux 用 epoll、BSD/macOS 用 kqueue，行为一致、性能不低于
各个专用组件；上层 `Z.Net` 的收发模型本来就不依赖具体驱动，因此把多驱动收敛成一个实现后，API 与网络语义不变，
编译组合和踩坑面却大幅缩小。

**能力口径**：CrossSocket-FPC 是 ZNetV2 专门优化、量身定制的网络接口，整套网络构件体系按 10 万连接并发设计，在 IOCP / epoll 这类事件驱动后端上接口层面跑到 10 万连接是可以的；但 10 万只是理论上的负载数字，不是实际单机的上限承诺，真实上限取决于 CPU 处理与负载能力、内存、硬盘与存储等硬件条件，普通机器能稳定承载几千并发就已到合理区间。

## 2. 命令模型

V2 的“发数据”不是裸 socket write，而是**命令**（`TZNet_Command` / `Z.Notify` 体系）：

| 概念 | 说明 |
| --- | --- |
| 命令 ID | 由 3 个 WORD 组成（类型、子类型、序号/标记），在 `Z.Notify` 中集中定义 |
| 命令体 | 变长字节块（`TMemoryStream` / `PByte` + Size），常用 `Z.Notify` 的 `TZNotify` |
| 命令名 / 结构化参数 | `Z.Notify` 提供“命令 + 若干 name=value 参数”的序列化形式，既用于握手鉴权也用于业务 |
| 发送接口 | `SendConsoleCmd`、`SendDirectConsoleCmd`、`SendStreamCmd`（大块走流式） |
| 底层接口 | `TZNet_Server` / `TZNet_Client` 统一抽象；底层由 PhysicsIO 转成 CrossSocket 的队列化收发 |

一次发送的生命周期：

1. 业务拼出命令（或 `TZNotify`）；
2. 提交到会话的发送队列（带优先级）；
3. 会话线程/Socket 引擎在可写时冲刷，按帧发送（长度前缀）；
4. 对端收到完整帧后，封装成命令回调到业务 `OnRecvCmd`；
5. 收到的命令要么被业务同步处理，要么交给工作线程池/命令队列异步处理（见 06 的线程模型）。

命令的“同步模式”与“异步模式”：

- **同步（过程式）**：`SendConsoleCmd(..., Sync)`，调用方等待对方回包（内部用信号量/事件做一次请求-应答）；
- **异步（消息式）**：投递后立即返回，回复走回调；
- **大包**：使用流式命令（`SendStreamCmd`），分片由 `Z.Net` 自动处理，不需要手动拆包。

## 3. 连接与鉴权

- **监听配置**：`CListenPort`、`CMaxLink`、`CConnectKeepAlive`（心跳间隔）、`CSessionTimeout` 等都在
  `TZNet_Server.Create` 里设定。
- **握手**：连接建立后客户端先发 `TZNotify`（含序列号、密码/口令、版本、期望的能力位）；
  服务端校验后在 `OnAskConnect` / `OnClientConnect` 里放行或断开。
- **口令**：支持明文口令（内部可叠加哈希/挑战）或自定义 token；默认字段包括
  `Z.Net.Notify` 约定的 `Client_ID`、`Client_UID`、`Password`、`Sequence` 等。
- **心跳**：收发任意命令都会刷新会话活跃时间；`CConnectKeepAlive` 到点未刷新即判离线并回调 `OnClientDisconnect`。
- **重连**：`TZNet_Client` 支持 `CConnectKeepAlive` + 连接失败自动重试（由 `OnClientConnect`/`OnClientDisconnect`
  通知应用层），重连后序列号机制保证旧应答不会被错认。
- **常见回调**：`OnAskConnect`（是否允许）、`OnClientConnect`、`OnClientDisconnect`、`OnRecvCmd`、
  `OnStreamNotify`（大块流式回传）、`OnConnectError`。

## 4. 双通道机制

高并发下把“控制面”和“数据面”分开，避免大量数据包把控制命令压死：

- 每条连接逻辑上有两个优先级通道：**主通道**（普通命令，按序）与 **直接通道**（`SendDirectConsoleCmd`，
  走队列头部优先发送）；
- 大流量数据（文件传输、p2pVM 转发）走流式接口，不占普通命令队列；
- 两条通道最终共享同一条 socket 写队列，但调度优先级不同，保证心跳、拒绝、中止等关键控制命令先出。

旧文档《双通道机制详解》《序列化的命令队列机制详解》《Zserver 的序列包机制》的结论已并入本节与下一节。

## 5. 序列包（多命令打包）

- 发送队列在冲刷时会把多个小命令合并成一个“序列包”一次 `send`，降低 syscall 次数与小包开销；
- 接收侧按帧头里的命令数量依次派发，对业务无感；
- 序列包最大长度由 `Z.Net` 的常量约束，超过则自动拆成多帧；
- 与“大块流式”的区别：序列包是**多个小命令的合批**，流式是**单个大对象的切片**。

## 6. p2pVM / 隧道

旧 ZNet 的两篇《基于 ZS 的 p2pVM 隧道技术》讲的是“让两个内网客户端借服务器做中继”：

- **概念**：客户端 A、B 都连到服务器 S；S 在内存里为 A、B 建立一对虚拟连接（p2pVM 隧道），A 发给 B 的字节
  经 S 转发，不落盘、不需要公网 IP / 端口映射；
- **接口**：服务端通过隧道对象创建会话对（旧称 p2pVM，V2 中在 `Z.Net` 的 Tunnel 体系里，类型别名
  `TPhysicsTunnel / TZClient / TZTunnel` 指向 CrossSocket 客户端门面）；
- **用法**：应用层只拿到两个“虚拟客户端”对象，按普通 `TZNet_Client` 读写；服务端 `OnTunnel` 风格回调里
  把两端绑定即可；
- **边界**：中继吞吐受服务器带宽限制；鉴权由外层连接决定，隧道本身不再重复握手；
- **V2 差异**：旧文里的驱动选择（ICS 等）已不存在，隧道底层统一走 CrossSocket-FPC，接口不变。

## 7. 背压与流控

- 会话内部有发送队列上限与水位线：达到上限时 `Send*` 返回失败或等待（取决于调用模式），不会无限堆内存；
- 接收侧按“读完即派发”处理，慢业务应把重活丢给线程池（`Z.Core` 的 `TCompute`），不要在 `OnRecvCmd` 里阻塞；
- 大流量场景建议：文件/大对象走流式命令 + 分片，控制指令走直接通道，业务处理使用队列线程；
- 关闭连接时未发完的队列默认尽力冲刷后断开（`Send_NULL` 用于“优雅收尾”标记，见 [09 常见坑](09-FAQ.md)）。

## 8. 旧文档对照与迁移要点

| 旧 ZNet 写法 / 概念 | ZNetV2 写法 |
| --- | --- |
| `uses Z.Net.Server.Synapse` / `Z.Net.Client.Synapse` | `uses Z.Net.PhysicsIO`，类型 `TPhysicsServer / TPhysicsClient` |
| `TZNet_Server_Synapse` / `TZNet_Client_Synapse` | 别名到 `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket` |
| ICS / ICS9 / DIOCP / Indy / 旧 CrossSocket 驱动 | **不存在，已废弃**；统一由 CrossSocket-FPC 实现 |
| 手工 `SendDirectConsoleCmd('', ...)` 传空命令做事 | 用 `Send_NULL` 语义（测试客户端显示 `Send_NULL`），不要发空名命令 |
| 旧 `Z.Define.inc` 里多接口开关 | 替换版 define 已删除这些开关，统一到 `PhysicsIO_On_FPC_CrossSocket` |

> 完整迁移工具链见 [07 工具链与迁移](07-Tools-Migration.md)；Demo 里的实际改法见 [08 Demo 向导](08-Demos.md)。
