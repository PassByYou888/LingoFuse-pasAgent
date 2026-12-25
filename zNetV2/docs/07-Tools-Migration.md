# 07 工具链与迁移（CodeBuilder / PRP / PascalMake / convoy）

这一篇合并旧 ZNet 的《ZNet 代码迁移工具使用文档》与 Z 系开源发布 SOP，按 V2 实际使用的工具链写。

## 1. 总体流水线

```mermaid
flowchart TD
    A["母体源码（<core-lib> 根、ObjectData、server、CrossSocket_FPC、ShareMemory-Queue、ScriptEngine …）"]
    B["发行树 source/（主库 Z.*.pas + Z.Define.inc + 替换版 PhysicsIO）"]
    C["副库 source/sec/（sec.*.pas，内部 uses 全部指向 sec.*）"]
    D["可提交的 ZNetV2 仓库工作树"]
    E["发布"]
    A -->|"SourceCodeBuilderTool.exe + ZNetV2.code_cfg（32+2 条规则）<br/>拷贝/过滤 · 文件头注释 · 强制包含 Z.Define.inc · 行尾统一 CRLF"| B
    B -->|"PRP.exe -M:ZNetV2_Secondary_Model.OX2 -D:source/sec"| C
    C -->|"复制 LICENSE / convoy / fp_compiler_test / demos(S、Q) / docs"| D
    D -->|"编译验证（FPC / Delphi / lazbuild）→ 用户拍板 → git commit/push"| E
```

所有产物都必须可**从配置 + 模型重新生成**：不要手工改 `source\` 里的生成结果（除了下节说的“领回 licenced 头”这类
需要以仓库为准的修正），否则下次重建会被覆盖。

## 2. CodeBuilder 配置 `ZNetV2.code_cfg`

生产配置：`<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2.code_cfg`（6,734 字节）。关键字段：

| 字段 | 原值 | 说明 |
| --- | --- | --- |
| `Output_Path` | `<repos>\zNetV2\source` | 发行树输出目录（宿主机 `<repos>` 结构；在别的机器上构建时改成自己的输出目录） |
| `Header_Mode` | `auto` | 自动识别源码类型插入文件头（含版权/描述） |
| `Line_Ending` | `crlf` | 行尾统一为 CRLF |
| `Strip_Include_Notes` | `True` | 去掉 `Z.Define.inc` 中的行尾注释 |
| `Include_Name` | `Z.Define.inc` | 每个 `.pas/.dpr/.lpr/...` 自动 `{$I}` 的文件 |
| `Rewrite_Filter` | `*.pas;*.dpr;*.dpk;*.pp;*.lpr;*.inc` | 参与改写的文件类型 |
| `Ensure_Include` | `True` | 没有 include 的自动补上 |

### 2.1 规则表（原 32 条）

| Rule | Source | Filter | Dest | 说明 |
| --- | --- | --- | --- | --- |
| 1 | `<core-lib>` | `*.pas`，排除 `Z.Define.inc;clear_.bat;*.md` | `/` | 主库根：拷贝 `.pas`，**排除母体 define**（防止旧的开发版 define 进树） |
| 2 | `<core-lib>\ObjectData` | `*.pas`，排除 `*.md;Z.ZDB2.Server.*.*;Z.ZDB2.Tier.pas;Z.ZDB2.Tool.CLI.pas` | `/` | 主库 ObjectData 单元 |
| 3–4 | 其他 `<core-lib>`\ 子目录（通用/密码/存储等） | `*.pas` | `/` | 主库补充单元 |
| 5 | `<core-lib>\server` | `*.pas`，排除 `Z.Net.PhysicsIO.pas;Z.Net.DoubleTunnelIO.ServMan.pas;Z.Net.DoubleTunnelIO.ServerManagerTypeDefine.inc;*.md` | `/` | 主库网络/服务器单元；**排除母体 PhysicsIO** |
| 6 | `<core-lib>\server\CrossSocket` | `*.pas`（旧驱动） | `/` | 旧接口源码（在 V2 中不参与实际编译路径，仅随母体规则机械收集） |
| 7 | `<core-lib>\server\CrossSocket_FPC` | `*.pas`，排除 `*.ox2;*.md` | `/` | **CrossSocket-FPC 实现（V2 唯一网络接口）** |
| 8–12 | 其余 `<core-lib>\server\*`、`<core-lib>\ShareMemory-Queue`、`<core-lib>\ScriptEngine` 等 | 各自 `*.pas`/`*.rc` 等 | `/` | 共享内存队列、脚本引擎等 |
| 13 | `<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode` | `*.*` | `/` | **替换覆盖**：投放改好的 `Z.Define.inc` 与统一门面 `Z.Net.PhysicsIO.pas`（覆盖母体被排除的那两份） |
| 14–23 | `<core-lib>\dll\` 等二进制/说明 | `*.dll;*.md` | `/../binary/` | 动态库与说明文档进 `binary\` |
| 24–31 | 根、ObjectData、Snappy、server、ShareMemory-Queue、CrossSocket_FPC、ReplaceCode（仅 `Z.Net.PhysicsIO.pas`）、ScriptEngine | 各原始 `*.pas`（未改写原料） | `/sec/` | **副库原料**：同一批源文件原样投放到 `source\sec`，等 PRP 改名成 `sec.*` |
| 32 | `<core-lib>\zAI\PascalUnitRewriteTool` | `*.lpr;ZNet_To_ZNetV2_Model.pas` | `/../convoy/` | 迁移工具源码与模型进 `convoy\` |

本次增量新增两条文档规则（紧接 32 条之后，不改动原 32 条）：

| Rule | Source | Filter | Dest | 说明 |
| --- | --- | --- | --- | --- |
| 33 | 文档母稿目录 `*.md`（含子目录） | `*.md` | `/../docs/` | 系统性文档进 `docs\`（当前仓库 11 篇） |
| 34 | 根 README 母稿（`README*.md`） | `README*.md` | `/../` | 仓库根 `README.md` / `README_EN.md` |

> CodeBuilder 的 `Dest` 接受 `/../` 与 `/../docs/` 这类相对输出根的路径（相对 `Output_Path` 的上一级）。
> 在 `<temp>` 做候选时，只需把配置里 `<core-lib>` 前缀改成 `<core-lib>`、`Output_Path` 改成临时目录即可复现全流程。

### 2.2 运行方式

```bat
:: 语法自检
SourceCodeBuilderTool.exe --check-config ZNetV2.code_cfg
:: 只看规则命中与文件数，不落盘
SourceCodeBuilderTool.exe --dry-run ZNetV2.code_cfg
:: 正式构建
SourceCodeBuilderTool.exe ZNetV2.code_cfg
```

典型日志（候选构建实测）：

```
rules used : 34  files selected : 578  copied : 12  excluded : 104  patched : 263  unchanged : 303
headers applied : 531  define planted : 0  include added : 3  directives ok : 363  bad : 0  errors : 0
RESULT: SUCCESS
define file index: 1 copy/copies of Z.Define.inc
```

- `define planted : 0` 表示树里的 define 不是“植入默认”而是由 Rule_13 明确覆盖来的替换版，且全树只有 1 份；
- 构建后可用 `Select-String -Path source\Z.Define.inc -Pattern 'PhysicsIO_On_\w+'` 自检：`ICS` / `ICS9` / `DIOCP` /
  `Synapse` / 旧 `CrossSocket` 开关应为 0 个，`PhysicsIO_On_FPC_CrossSocket` 存在（替换版正文残留 1 处非目标
  平台条件分支符号 `PhysicsIO_On_Indy`，不在 Windows/Linux/BSD 编译路径上，V2 不支持 Indy）；
- 四条 WARNING 是旧配置既有的“Root 与 ObjectData 同名文件重复”（`Z.ZDB.ItemStream_LIB.pas`、`Z.ZDB2.FileEncoder.pas`），
  不影响结果。

### 2.3 重建的坑（务必知道）

1. **重跑 CodeBuilder 会把原料重新投放进 `source\sec`**：Rule_24–31 每次都把 265 个未改名的 `Z.*` 原料丢进 `/sec/`。
   - 正确顺序：在**全新的** `source\sec` 上跑一次 PRP（一次把原料全部改成 `sec.*`），之后不要再重跑 CodeBuilder；
   - 若重跑了：先删掉 `sec\` 里新出现的未改名 `Z.*` 原料（保留 `sec.*` 与 `Z.MD5_*`），再对新增原料补跑 PRP，
     或者干脆清空 `sec\` 从头来。
2. **重跑 CodeBuilder 会把主库两份 Indy 衍生文件的许可头覆盖掉**：`Z.FP.Net.Winsock2.pas`、`Z.FP.Net.Wship6.pas`
   的 head 注释会被重新生成。重建后从仓库 `git show HEAD:source/Z.FP.Net.Winsock2.pas` 拷回这两份（或手工恢复原头）。
3. **`<repos>\zNetV2\source` 是生产输出目录**：候选样本阶段不要把 `Output_Path` 指到它，放 `<temp>\...`，用户拍板后才落生产。

## 3. 替换版 Z.Define.inc（单接口的关键）

- 位置：`<core-lib>\zAI_Key\SourceCodeBuilderTool\ZNetV2_ReplaceCode\Z.Define.inc`（14,290 字节，2026-10-11）；
- 由 Rule_13 以 `*.*` 整目录覆盖到输出根；Rule_1 的排除项保证母体 `<core-lib>\Z.Define.inc` 不会进树；
- 替换版删掉了旧多接口开关，统一到 `PhysicsIO_On_FPC_CrossSocket`——这与“ZNetV2 只有 CrossSocket-FPC
  一个网络接口，其余接口全部废弃”的口径一一对应；
- 替换版在 CodeBuilder 中会被 `Strip_Include_Notes=True` 去掉行尾注释，指令集合不变；
- 同目录的 `Z.Net.PhysicsIO.pas` 也被 Rule_13 覆盖进主库，同时以原料身份进 `sec\` 并被 PRP 改成 `sec.Net.PhysicsIO.pas`
  （`uses` 指 `sec.*`，`{$I ..\Z.Define.inc}` 指主库，可单独编副库）。

自检命令：

```powershell
Select-String -Path <repos>\zNetV2\source\Z.Define.inc -Pattern 'PhysicsIO_On_\w+' | Select -Expand Matches | Select -Expand Value | Sort -Unique
# 期望：出现 PhysicsIO_On_FPC_CrossSocket；不出现 ICS/ICS9/DIOCP/Synapse/旧 CrossSocket 开关（残留的
# PhysicsIO_On_Indy 是非目标平台条件分支文本，不参与编译）
```

## 4. sec 副库生成（PRP + OX2 模型）

**副库是什么**：把主库 `Z.*` 的一份副本按统一模型整体改名成 `sec.*`，单元内 `uses` 全部同步改成 `sec.*`，
让这一份可以独立编译、独立打包，或作为“内置服务/内置依赖”嵌进主程序而不再外部引用（例如把 LingoFuse 这类
外部库做成 Pascal 内置运行时）。主库的 `Z.*` 一个字母不动；`sec.*` 是独立副库，两者可同进程共存（符号前缀不同）。
这一机制与 Pascal 命名重写开发体系的完整挂钩、项目改写步骤与 LingoFuse 例子见 [10 副库与 Pascal 命名重写开发体系](10-Secondary-Library.md)。

工具：

- `<core-lib>\zAI\Binary\PRP.exe`（2026-12-17 构建）——批量改写引擎；
  `<core-lib>\zAI\Binary\PascalRewriteModelCli.exe`——查看/校验 OX2 模型（`inspect-ox2`）；
- 模型：`<core-lib>\zAI\PascalUnitRewriteTool\ZNetV2_Secondary_Model.OX2`（6,371 字节，2026-12-18）——
  280 条 Unit 改名（`Z.*` → `sec.*`）+ 47 条 Pattern（`uses`/标识符/指令中的名称替换），源模型 `ZNetV2_Secondary.OX2`；
- 旧内嵌工具 `update_znetv2_to_sec.exe`（2026-08-18）内嵌旧模型，只能改 173/265，**不要再用**。

命令（在候选样本上）：

```bat
<core-lib>\zAI\Binary\PRP.exe -M:<core-lib>\zAI\PascalUnitRewriteTool\ZNetV2_Secondary_Model.OX2 -D:<temp>\zNetV2_build\source\sec
```

- PRP 结束时退出码可能为 1，但文件已实际改写成功——以结果文件为准（`sec.*` 数量、`uses` 指向）判定；
- 特例：`Z.ZDB2.DataSet.Index.pas` 改名为 `sec.ZDB2.DataSet.Index_LIB.pas`（模型显式规定），不能按普通规则硬改；
- 输出编码：PRP 写出为 GBK（无 BOM），而仓库原 `sec\` 为 UTF-8 BOM；逐字节对比有 20 个文件仅编码不同、245 个完全相同。
  统一转 UTF-8 BOM 与否属于待拍板项（见 09 FAQ）。

## 5. PascalMake / fp_compiler_test

- `fp_compiler_test\test_.lpi`、`test_shell_runner.lpi`：用 FPC 验证主库/副库在两种搜索路径
  （`..\source`、`..\source\sec`）下都能完整编译的工程；
- Z 系另有 PascalMake 工具用于批量编译大量 Demo 工程；本仓库沿用 `lazbuild` / `dcc32` 命令行做全量验证即可。

## 6. convoy：旧 ZNet → ZNetV2 迁移工具

`convoy\` 里是迁移工具源码与模型：

| 文件 | 作用 |
| --- | --- |
| `ZNet_To_ZNetV2_Model.pas` | 旧 ZNet → V2 的改写规则模型源 |
| `update_znet_to_znetv2.lpr/.lpi` | 批量把旧 ZNet 源码改写成 V2 风格（单元名、标识符、已废弃接口引用等） |
| `update_znetv2_to_sec.lpr/.lpi` | 生成 `sec.*` 副库的图形/命令行前端（当前模型已迁到 OX2 + PRP） |
| `ZNet 代码迁移工具使用文档.md` | 原使用说明 |

迁移动作中与网络接口有关的规则（V2 口径）：

- `Z.Net.Server.Synapse` / `Z.Net.Client.Synapse` 等旧驱动单元 → `Z.Net.PhysicsIO`；
- `TZNet_Server_Synapse` / `TZNet_Client_Synapse` → `TPhysicsServer` / `TPhysicsClient`（即 CrossSocket-FPC 的
  `TZNet_Server_FP_CrossSocket` / `TZNet_Client_FP_CrossSocket`）；
- 同一 `uses` 子句内若重复出现 `Z.Net.PhysicsIO` 要去重（FPC 报 `Duplicate identifier Z.NET.PHYSICSIO`）；
- 旧驱动已**全部废弃**，没有“切回某接口”的开关。

## 7. 标准发布流程（八阶段，来自 `<docs-kb>`）

1. 读知识库（`<docs-kb>\00_核心流程_开源发布三步.md`、`70_L5_AI\PascalUnitRewriteTool.md`、`80_DEMOS\CodeBuilder.md` 等）；
2. 还原并观察仓库现状（`git status` 干净、记录 HEAD）；
3. 在临时目录搭候选配置并构建（`--check-config` → `--dry-run` → 正式）；
4. 生成副库（PRP）+ 带入仓库固有文件（LICENSE、convoy、fp_compiler_test、两处许可头修正）；
5. 增量 Demo：S/Q 两盘白名单过滤复制，机械迁移旧接口引用；
6. 写文档（旧文档读透后全部重构）；
7. 编译验证（FPC 主/副、Delphi、lazbuild 全量）与报告（列出样本、校验、待拍板项）；
8. **用户拍板后**才落生产目录、`git commit`、`git push`，并同步知识库。
