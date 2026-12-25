# 08 Demo 向导

本仓库的 `demos\` 来自共享盘两套现成的 ZNetV2 示例，按工具链白名单过滤后入库（只收源码与工程文件，剔除
二进制、日志、编译产物、临时目录）。两套示例互为镜像：Windows 用 Delphi 版，跨平台/Lazarus 用 Lazarus 版。

| 目录 | 来源 | 文件数 | 工程形态 |
| --- | --- | --- | --- |
| `demos\delphi\ZNet_Demo\` | `<demos>\ZNet_Demo` | 502 | `.dpr/.dproj/.dfm`，编号 `_1400`–`_1498` 共 96 个工程 + `Common\` |
| `demos\delphi\CrossScoket_Demo\` | `<demos>\CrossScoket_Demo` | 72 | 16 个工程，编号 `_1150`–`_1164` |
| `demos\lazarus\ZNet_Demo\` | `<demos>\ZNet_Demo` | 396 | `.lpr/.lpi/.lfm`，与 Delphi 版一一对应 96 个工程 + `Common\` |
| `demos\lazarus\CrossScoket_Demo\` | `<demos>\CrossScoket_Demo` | 69 | 16 个工程，与 Delphi 版一一对应 |

白名单过滤规则：只保留 `.pas .dpr .dproj .dfm .lpi .lpr .lfm .res .inc .md .ps1 .sh .py .cmd .manifest .rc .diff`；
排除 `Binary/Temp/scratch/build/evidence/verify/_pcp/__history/__recovery/bin/lib/obj/dcu` 等目录及
`exe/dcu/ppu/o/log/png/csv/bin/bak/lps/identcache/local/stat/org/tmp/~*` 等文件。
图形 Demo 目录的 `_1494_delphi_linux`（Delphi Linux 交叉验证目录）未纳入；入库为 1039 个文件、约 30.6 MB，0 个 exe/log/png/dcu。

## 1. 命名与端口约定

- 编号：`_NNNN_名称`，一对服务端/客户端成对出现（如 `_1400_HelloServer` / `_1401_HelloClient`）；
- 端口：从 **9820** 起，每对工程 **+10**（9820、9830、9840……），`CListenPort` 与客户端 `CDefaultPort` 对应；
- 同时运行多个 Demo 时互不冲突，因为端口不同；注意防火墙放行对应端口。

## 2. ZNet_Demo（编号 1400–1498）

基础网络能力，从最简单的 Hello 到 C4、FS3：

| 编号段 | 主题 | 说明 |
| --- | --- | --- |
| 1400–1401 | HelloServer / HelloClient | 最小服务端/客户端：监听 9820、连接、断开日志 |
| 1402–1421 | 命令、流、认证、自定义服务 | 标准收发、序列包、大块流、口令/Token 鉴权、服务端/客户端双向回调 |
| 1420–1459 | 双通道、大流量、文件传输、p2pVM 隧道 | 高并发收发、背压、点对点中继（见 03） |
| 1460–1489 | C4 服务注册、DP 并网、事件桥、主循环 | C4 集群应用示例（见 04） |
| 1490–1498 | 数据库/文件系统/探测/工具 | `_1495_C4Templet`（C4 模板）、`_1496_NetProbe`（网络探针）、`_1497_FS3VaultServer` / `_1498_FS3VaultClient`（FS3 网盘）等 |

> 各编号的具体入口以工程内 `README.md`（如有）与 `.dpr/.lpr` 顶部注释为准；本表给出主题分组，方便找例子。

## 3. CrossScoket_Demo（编号 1150–1164）

专门演示 CrossSocket-FPC 这一层的能力与边界（C4/FS 之外的裸连接场景）：

- 1150–1153：基本连接、端口、收发；
- 1154–1159：高并发大量连接、长连接心跳、异常断开与重连；
- 1160–1164：大流量、流控、性能对比。

它是验证“唯一网络接口 CrossSocket-FPC”最直接的示例集，编译时同样只需要 `Z.Net.PhysicsIO` 门面单元。

## 4. V2 对 Demo 的迁移动作（以 Lazarus 版 ZNet_Demo 为例）

图形 Demo 目录原版 Lazarus `ZNet_Demo` 有 **91 个文件**引用上一代旧驱动单元
`Z.Net.Server.Synapse` / `Z.Net.Client.Synapse` 与类型 `TZNet_Server_Synapse` / `TZNet_Client_Synapse`。
在“ZNetV2 只有 CrossSocket-FPC、旧接口全部废弃”的口径下，这些写法不属于可选项，必须迁移：

1. 在 `uses` 中用 `Z.Net.PhysicsIO` 替换 `Z.Net.Server.Synapse` / `Z.Net.Client.Synapse`；
2. 把 `TZNet_Server_Synapse` → `TPhysicsServer`，`TZNet_Client_Synapse` → `TPhysicsClient`
   （它们就是 `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket` 的别名）；
3. 同一 `uses` 子句内因替换产生重复的 `Z.Net.PhysicsIO`（FPC 报 `Duplicate identifier Z.NET.PHYSICSIO`）去重——
   共处理 57 个文件（重复项不连续，必须按子句去重而不是相邻去重）；
4. 注释里残留的 “Synapse” 字样属于历史注释，后续可逐步清理，不影响编译。

Delphi 版 `ZNet_Demo` 本来使用的就是 `Z.Net.PhysicsIO` + `TPhysicsServer`，无需改动；
两套 `CrossScoket_Demo` 也未引用旧驱动，原样入库。

**注意**：这一步不是“发行版才砍接口”——V2 本身就只有 CrossSocket-FPC，新写 Demo 时直接用
`Z.Net.PhysicsIO`，不要再引入任何 `Synapse/Indy/ICS/DIOCP` 相关单元。

## 5. 编译与运行

Lazarus 全量（本仓库验证方式）：

```powershell
# 对 96 个 ZNet_Demo 工程逐个：
<Lazarus>\lazbuild.exe --opt=-Fu<repo>\source --opt=-Fu<repo>\source\sec --opt=-Fi<repo>\source <工程>.lpi
# 对 16 个 CrossScoket_Demo 工程同理
```

本次全量验证结果：ZNet_Demo 96/96 通过，CrossScoket_Demo 16/16 通过（结果表见发布报告）。

Delphi：

- IDE 打开 `.dproj`，确认搜索路径含 `source`、`source\sec`、`Common`；
- 或命令行 `dcc32 -U<repo>\source;<repo>\source\sec -I<repo>\source xxx.dpr`；
- 实测 `_1400_HelloServer` 编译 237,170 行、约 4.6 秒，产出 exe 约 5.9 MB。

运行：先起 Server 再起 Client；关闭客户端，服务端窗口应打印断开日志并清理会话。

## 6. 常见问题

| 现象 | 原因与处理 |
| --- | --- |
| 编译报找不到 `Z.Net.Server.Synapse` 等 | 用了旧 Demo 或旧工程路径；确认引用的是 `Z.Net.PhysicsIO`，并检查搜索路径里没有混入旧 `<core-lib>\server` 目录 |
| `Duplicate identifier Z.NET.PHYSICSIO` | 同一 `uses` 子句重复列出该单元；去重（见第 4 节） |
| 客户端连不上 | 服务端未起或端口被占；对照编号确认端口（9820 +10 递增），检查防火墙 |
| 编译提示缺少 DLL | 把 `binary\dll\*` 复制到 exe 同目录或加入 PATH |
| Lazarus 报 `invalid build mode "Release"` | 本仓库 `.lpi` 只有默认模式，不要加 `--bm=Release` |