# 10 副库 `sec.*` 与 Pascal 命名重写开发体系

> 副库（`source\sec\`）不是另起炉灶的第二套网络库，而是主库 `Z.*` 按统一模型整体改名后的命名空间副本。它与 Z 系
> **Pascal 命名（单元）重写开发体系**直接挂钩：基于 ZNet 开发的项目系统，可以用这套重写体系把项目自身的依赖从
> `Z.*` 批量改成 `sec.*`，项目从此依赖副库而不是主库；改写完成后，主库与副库可以合并进同一个 Pascal 工程，
> 把网络与分布式运行时静态内置，不再需要外部动态库。这条路线只在 Pascal 体系里成立，其它语言仍然要走动态库。

## 副库是什么

副库位于 `source\sec\`，现有 265 个文件：182 个 `sec.*.pas`、79 个 `sec.*.inc`、2 个 `Z.MD5_32.asm` / `Z.MD5_64.asm` 以及对应的 2 个 `.obj`，也就是 261 个 `sec.*` 文件加 4 个保留原名的汇编与目标文件。它的内容来自主库 `Z.*` 的一份副本：`unit` 名改成 `sec.*`，单元里所有 `uses` 与 include 同步切到 `sec.*`，主库的 `Z.*` 文件一个字母不动。

以网络门面为例，`source\sec\sec.Net.PhysicsIO.pas` 首行是 `unit sec.Net.PhysicsIO;`，通过 `{$I ..\Z.Define.inc}` 共用主库这份替换版 define，接口段 `uses sec.FP.Net.Server.CrossSocket, sec.FP.Net.Client.CrossSocket;`，并把 `TPhysicsServer`、`TPhysicsClient` 别名到 `TZNet_Server_FP_CrossSocket`、`TZNet_Client_FP_CrossSocket`。副库的对外语义与主库完全一致，唯一网络接口仍然是 CrossSocket-FPC，并没有因为改名而分叉出第二套网络实现。全库只有一处文件名特例：`Z.ZDB2.DataSet.Index.pas` 在副库里叫 `sec.ZDB2.DataSet.Index_LIB.pas`，这是 `ZNetV2_Secondary_Model.OX2` 模型里显式规定的，不能按普通规则硬改。

副库由 `ZNetV2_Secondary_Model.OX2` 经 `PRP.exe` 批量生成（280 条 Unit 改名规则加 47 条 Pattern 符号规则），模型的工作区原版是 `ZNetV2_Secondary.OX2`。因为主库与副库只是前缀不同、各自以 unit 为作用域，两套命名空间可以在同一个进程里共存；副库既可以单独放入搜索路径独立编译，也可以作为“内置依赖”直接编进主程序。

## 与 Pascal 命名重写开发体系的挂钩

这套重写体系就是 PascalUnitRewriteTool：`<core-lib>\zAI\PascalUnitRewriteTool\` 下的 GUI 建模器 `PascalRewriteModel.exe`、配置命令行前端 `PascalRewriteModelCli.exe`、批量执行器 `<core-lib>\zAI\Binary\PRP.exe`，以及核心引擎 `<core-lib>\ScriptEngine\Z.Pascal_Code_Tool.pas`。它做的事不是简单查找替换，而是按 `.OX2` 模型对整棵 Pascal 源码树做语义级改写，模型由三条规则流组成：

1. Unit 规则：给出旧文件名到新文件名的映射，改写文件本身的名字，并同步修改代码里的 `unit`、`program`、`uses` 以及 `{$I ...}` / `{$INCLUDE ...}` include 指令。
2. Pattern 规则：对 Pascal 词法 token 做符号改名，满足单词边界，跳过注释、字符串字面量和编译指令，用来改类名、类型名、常量名等标识符。
3. Custom 规则：按文件通配符（例如 `*.dfm`、`*.lfm`、`*.dpr`、`*.md`、`*.inc`）做纯文本替换，覆盖 Pascal 词法之外、但又必须跟着改名的文本。

对一个基于 ZNet 开发的项目系统来说，标准玩法是：项目先在主库 `Z.*` 上正常开发；当需要“去掉主库依赖”或“把依赖静态内置”时，用这套重写体系为项目建立一份把 `Z.*` 改写成 `sec.*` 的模型，再由 `PRP.exe` 批量重写项目源码。重写后的项目不再 `uses Z.*`，而是 `uses sec.*`——也就是改为依赖 ZNet 副库编译。副库本身正是同一套体系的产物，所以“生成副库”和“把项目改到副库上”共用同一种模型格式和同一个执行器。

```mermaid
flowchart TD
    A["基于 ZNet 的项目系统（uses Z.*）"] --> B["PascalUnitRewriteTool 建模：Z.* → sec.*（Unit / Pattern / Custom）"]
    B --> C["PRP.exe 批量改写项目源码"]
    C --> D["项目改为 uses sec.*，不再依赖主库 Z.*"]
    D --> E["与 ZNetV2 副库 source/sec 一起编译"]
    E --> F["同一个 Pascal 可执行文件：网络运行时静态内置，无动态库"]
```

### 落地步骤

1. 先在主库上把项目开发、编译、运行跑通：搜索路径放 `source\`，代码里 `uses Z.*`，网络访问统一经 `Z.Net.PhysicsIO`。
2. 建模型：把项目自身用到或受影响的 `Z.*` 单元列入 Unit 规则（`Z.* → sec.*`，连同 `.inc` 一起），符号改名放 Pattern，凡是需要在 `.pas`、`.inc`、`.dfm`、`.lfm`、`.dpr` 等文本里同步改的地方都要配 Custom 通配符。可以用 `PascalRewriteModel.exe` 的 GUI 建模，也可以先写 `pascal-unit-rewrite/v1` JSON 任务单再用 `PascalRewriteModelCli.exe build` 生成工作区与执行模型。
3. 把项目复制到临时目录，用执行模型跑批量改写：`PRP.exe -M:<模型_Model.OX2> -D:<项目目录>`。必须显式传 `-M:` 并指向 `_Model.OX2` 执行模型，不能传 GUI 工作区原版；缺 `-M:` 时 PRP 会静默回退到内置默认模型，可能误改大量文件。
4. 以产物判定结果，不要只看退出码：PRP 成功时也可能返回 1；检查文件已改名、`unit` 名与文件名一致、`uses` 全部指向 `sec.*`、没有残留 `Z.*`。
5. 做全量编译验证（FPC 3.2.2 与 Delphi 37.0 至少各跑一种，最好两种都跑）。副库通过 `{$I ..\Z.Define.inc}` 引用主库根目录下的替换版 define，所以搜索路径与 include 路径要包含 `source\`，单元路径包含 `source\sec\`（只走副库的项目则只需副库加这份 define）。
6. 把重写后的项目与 `source\sec\` 一起编译、发布：网络与分布式运行时直接编进 exe / so / dll，运行时不再加载 ZNet 动态库。

## 主库与副库怎样合并到一起

所谓“主库和副库合并到一起”，不是把两份源码手工拼成一个文件，而是让同一个 Pascal 工程同时容纳两个命名空间：被改写的项目代码只认 `sec.*`，项目里仍走主库的旧模块或第三方库继续用 `Z.*`，两边 `uses` 各自指向自己的单元，同名短类型按 unit 限定作用域互不冲突，最终链接进同一个可执行文件或动态库，并在同一个进程里共存。如果项目已经完全改到副库上，也可以只带 `source\sec\` 走单副库形态；两种形态都能把 ZNetV2 的网络运行时静态内置，区别只是要不要保留主库命名空间给别的模块用。

这样做带来的直接好处有三点：依赖变成源码级内置，部署时不用再随包分发和加载外部动态库；版本随主程序一起编译，不会出现运行期动态库与源码不匹配；副库与主库共享同一份替换版 `Z.Define.inc` 和同一个 CrossSocket-FPC 接口，行为不会分叉。

## 为什么仅限 Pascal 体系

重写体系改写的对象是 Pascal 的源码结构——单元与文件名、`uses`、include 指令、标识符、窗体与工程文本，因此它天然只服务 Pascal 体系。Delphi、Free Pascal（FPC）和 Lazarus 都在这个范围内，可以共用同一套模型和 PRP 执行器。

LingoFuse 是这条路线最典型的例子。LingoFuse 常规对外分发的是动态库（Windows 的 `LingoFuse64.dll` / `LingoFuse32.dll`、Linux 的 `liblingofuse.so`、macOS 的 `liblingofuse.dylib`）加 C ABI，供 C#、Python、Go、C++ 等语言调用；而在 Pascal 体系里，通过副库技术把它的 ZNetV2 相关依赖改成 `sec.*` 并静态编入调用方工程（LingoFuse 仓库的 `pascal\ZNetV2\source\sec` 就是这套副库镜像），就可以直接跳过动态库加载，得到一份内置的 Pascal 运行时。反过来，C#、Python、Go、C++ 等非 Pascal 语言没有这条源码级重写链路，也就没有“副库静态合并”可取，仍然要老老实实走动态库与 C ABI。

## 边界与注意事项

副库不改语义，只改命名空间：主库和副库的唯一网络接口都是 CrossSocket-FPC，副库的 `sec.Net.PhysicsIO` 原料必须来自 CodeBuilder 的 Rule_30（`ZNetV2_ReplaceCode\Z.Net.PhysicsIO.pas` 替换版），`Z.Define.inc` 也必须用替换版，不能拿旧的多接口门面来改名。

重写时最容易踩的坑是 Custom 漏后缀：只配 `*.pas` 而漏掉 `*.inc`、`*.dfm`、`*.lfm` 时，`model check ok.` 不会报警，编译却会报 `Identifier not found`。改 `.dpr` 程序名也要单独配 `*.dpr` 的 Custom 规则。建模型时还要注意同名源文件在 Unit 规则里会折叠（`ZNetV2_Secondary` 就是从 292 条折叠成 280 条），需人工核对保留项。

执行 PRP 前一定先备份或复制项目到临时目录；PRP 写回时可能做编码与行尾规范化（ASCII 转 ANSI 无 BOM、非 ASCII 的 UTF-8 无 BOM 写回加 BOM、LF 转 CRLF 等），改完要审查 diff 并全量编译。不要再用旧的 `update_znetv2_to_sec.exe`，它内嵌的旧模型只能改 173/265。副库生成侧还有一条仓库铁律：CodeBuilder 每次重建都会把未改名的原料重新投放到 `/sec/`，正确做法是在全新的 `source\sec` 上只跑一次 PRP，保留 261 个 `sec.*` 与 4 个 `Z.MD5_*`；重跑过 CodeBuilder 后要把新投放的未改名 `Z.*` 原料清掉或整目录重新 PRP。

## 相关入口

仓库内：副库目录 `source\sec\`，生成细节见 [07 工具链与迁移](07-Tools-Migration.md) 第 4 节，搜索路径见 [02 快速开始](02-QuickStart.md)，副库常见坑见 [09 常见坑与排查](09-FAQ.md)。

工具侧：`<core-lib>\zAI\PascalUnitRewriteTool\`（`PascalRewriteModel.exe`、`PascalRewriteModelCli.exe`、`ZNetV2_Secondary_Model.OX2` 等 `.OX2` 模型）、`<core-lib>\zAI\Binary\PRP.exe`、`<core-lib>\ScriptEngine\Z.Pascal_Code_Tool.pas`。

知识库侧：`<docs-kb>\70_L5_AI\PascalUnitRewriteTool.md` 记录模型结构、GUI/CLI 用法与已知问题，`<docs-kb>\10_MAP\ZNetV2-Special-Release.md` 记录 ZNetV2 特殊发行形态与副库生成口径。

LingoFuse 侧：`<lingofuse-root>\pascal\ZNetV2\source\sec\`（副库镜像）、`<lingofuse-root>\pascal\readme.md`（动态库与单元搜索路径说明）。