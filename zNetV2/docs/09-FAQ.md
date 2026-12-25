# 09 常见坑与排查

## A. 方向类（最容易犯）

### A1. 以为 V2 还支持多种网络接口

**事实**：ZNetV2 只有 **CrossSocket-FPC** 一个网络接口。ICS、ICS9、DIOCP、Indy、Synapse、旧版 CrossSocket
全部废弃，CrossSocket-FPC 已可替代所有旧网络通讯组件。因此在 V2 里：

- 不存在“选哪个驱动”的问题，不要去找 `PhysicsIO_On_ICS` / `PhysicsIO_On_Synapse` 这类开关；
- 旧代码/旧 Demo 里出现 `Z.Net.Server.Synapse`、`TZNet_Server_Synapse` 等，一律迁移到
  `Z.Net.PhysicsIO` + `TPhysicsServer / TPhysicsClient`；
- 文档里不要把“多接口”写成可选方案——它们已废弃，不是 V2 的能力面。

### A2. 用了母体 `<core-lib>\Z.Define.inc`

**事实**：母体根目录的 define 还带旧接口开关（ICS/ICS9/DIOCP/Synapse/旧 CrossSocket），是开发期遗留；
V2 必须用 CodeBuilder 工具目录里的替代版：

```
<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc
```

替换版删除了上述旧接口开关，统一到 `PhysicsIO_On_FPC_CrossSocket`。配套的
`ZNetV2_ReplaceCode\Z.Net.PhysicsIO.pas` 提供统一门面。CodeBuilder 配置里 Rule_1 排除母体 define、Rule_13 投放
替换版，正是为了保证输出树里只有替换版这一份。

自检：

```powershell
Select-String -Path <repos>\zNetV2\source\Z.Define.inc -Pattern 'PhysicsIO_On_\w+' | Select -Expand Matches | Select -Expand Value | Sort -Unique
```

自检标准：必须出现 `PhysicsIO_On_FPC_CrossSocket`；不得出现 `ICS` / `ICS9` / `DIOCP` / `Synapse` / 旧 `CrossSocket`
开关。若看到旧接口开关 —— 树里是母体 define，必须用替换版覆盖后重新校验。（替换版正文残留 1 处非目标平台的
`PhysicsIO_On_Indy` 条件分支文本，不在 Windows/Linux/BSD 编译路径上，V2 不支持 Indy。）

## B. 构建工具类

### B1. 重跑 CodeBuilder 后 `source\sec` 冒出 265 个 `Z.*`

Rule_24–31 每次构建都会把副库原料重新投放到 `/sec/`。正确做法：在**全新** `source\sec` 上只跑一次 PRP；
如果重跑了 CodeBuilder，把新投放的未改名 `Z.*` 原料删掉（保留 `sec.*` 和 4 个 `Z.MD5_*`），或清空 `sec` 重新 PRP。

### B2. PRP 退出码 1 但文件没失败

`PRP.exe` 批量改写完成后可能返回 1；以结果为准：统计 `sec.*` 数量（应为 261 个，另有 4 个 `Z.MD5_*`）、
抽查 `sec.Net.PhysicsIO.pas` 的 `uses` 是否指向 `sec.*`。不要用旧的内嵌工具 `update_znetv2_to_sec.exe`（旧模型只改 173/265）。

### B3. 副库编码不统一

PRP 输出为 GBK 无 BOM，仓库原版 `sec\` 为 UTF-8 BOM：265 个文件里 245 个逐字节相同，20 个仅编码不同。
两种都能编；若要统一成 UTF-8 BOM 可作为后续整理项（需重新跑编验证）。

### B4. 两份文件许可头被覆盖

CodeBuilder 会重写 `Z.FP.Net.Winsock2.pas`、`Z.FP.Net.Wship6.pas` 的文件头（含 Indy 衍生代码版权说明）。
重建后应从仓库 `git checkout -- source/Z.FP.Net.Winsock2.pas source/Z.FP.Net.Wship6.pas`（或从构建前备份拷回）。

### B5. 配置里的 `<core-lib>` 前缀

生产配置以宿主机 `<core-lib>` 为母体根。换机器构建时把该前缀替换成 `<core-lib>`（映射到 `<core-lib>`），
注意**不要带尾部反斜杠**，否则拼接出 `<core-lib>\ObjectData` 这种双反斜杠路径。

### B6. `Output_Path` 与候选目录

生产 `Output_Path=<repos>\zNetV2\source`。候选样本阶段把 `Output_Path` 指向临时目录（如 `<temp>\zNetV2_build\source`），
确认无误并经拍板后才落生产；这样随时可删临时目录回退，不碰 `<repos>\zNetV2` 与原配置。

## C. 编译类

### C1. FPC：`-FU` 目录不存在

`fpc.exe -FUout` 前先 `mkdir out`，否则泛型单元编译报 `Compilation raised exception internally / I/O error: File not open`。

### C2. lazbuild 参数写法

`lazbuild` 不吃裸 `-Fu` / `-Fi`，必须写 `--opt=-Fu<path>`、`--opt=-Fi<path>`；且 `.lpi` 只有默认构建模式，
加 `--bm=Release` 会报 `invalid build mode "Release"`。

### C3. FPC `Duplicate identifier Z.NET.PHYSICSIO`

同一 `uses` 子句被重复插入 `Z.Net.PhysicsIO`（机械迁移产生，且往往不相邻）。按 `uses` 子句去重，不要只去相邻重复。

### C4. Delphi/FPC 编译器差异

- FPC 单元首行要 `{$DEFINE FPC_DELPHI_MODE}`（FPC 版的 `.pas` 与 `.lpr` 已带），`Z.Define.inc` 会自动 `{$MODE delphi}`；
- `Z.Define.inc` 在 FPC 下自动识别 `WINDOWS/LINUX/BSD/OSX`；不要在代码里硬编码 `ifdef WINDOWS` 去替代安装平台判断；
- 双编译器支持是 ZNetV2 的硬要求，改动后两个编译器都要过。

### C5. 实测基线（参考）

| 验证项 | 范围 | 结果 |
| --- | --- | --- |
| FPC 主库冒烟 | `Z.Core, Z.Net` | 211,079 行，17.8 秒，通过 |
| FPC 主库大范围 | `Z.Core,Z.Net,Z.Net.C4,Z.Net.C4_Console_APP,Z.ZDB2.Thread,Z.Net.C4_FS3,Z.Net.C4_UserDB` | 267,863 行，24.1 秒，通过 |
| FPC 副库 | `sec.Core, sec.Net, sec.Net.C4` | 255,543 行，23.0 秒，通过 |
| Delphi 37.0 | `_1400_HelloServer` | 237,170 行，4.58 秒，通过，exe 5.9 MB |
| lazbuild | `demos\lazarus\ZNet_Demo` | 96/96 通过 |
| lazbuild | `demos\lazarus\CrossScoket_Demo` | 16/16 通过 |

## D. 运行类

| 现象 | 排查 |
| --- | --- |
| 连接被立即断开 | 握手 `TZNotify` 字段不全或口头令不对；看服务端 `OnAskConnect` 日志 |
| 过一段时间就断 | `CConnectKeepAlive` 心跳未启用；业务线程阻塞导致心跳无法发送 |
| 发送返回失败/内存上涨 | 发送队列到上限（对端慢或业务在 `OnRecvCmd` 阻塞）；把重活交给 `TCompute`，大流量走流式 |
| `Send_NULL` 相关 | 旧代码用 `SendDirectConsoleCmd('', ...)` 传空命令；V2 语义是 `Send_NULL`，不要发空名命令 |
| 找不到 DLL | `binary\dll\*.dll` 复制到 exe 同目录或 PATH |
| 端口冲突 | 每对 Demo 端口 = 9820 + 10×序号；同时只起需要的工程 |
| 中文乱码 | 源码应为 UTF-8 BOM；PRP 生成的 sec 文件是 GBK，若工程按 UTF-8 读需转码 |

## E. 仓库文件约定

- `source\include_path.txt`：母体 Delphi 搜索路径清单（含 `<repos>\zNetV2\source`），属于原仓库保留文件，
  仅作历史/参考，现代工程以项目自身搜索路径为准；
- `LICENSE`：MIT（Copyright (c) 2026 老张）；
- 仓库根 `.gitignore`：忽略 `*.exe *.dll *.dcu *.ppu *.o *.a *.log *.stackdump lib obj bin .DS_Store` 等编译产物；
- `docs\`：即本目录 10 篇文档；`README.md` / `README_EN.md` 为入口；
- 提交前必须汇报给用户拍板；`<repos>\zNetV2` 与生产配置 `<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2.code_cfg` 未被授权前不得改动。