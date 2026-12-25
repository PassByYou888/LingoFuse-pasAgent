# 02 快速开始

## 1. 准备

把仓库克隆到任意目录（以下用 `ZNetV2` 表示仓库根）：

```bat
git clone https://github.com/PassByYou888/zNetV2.git ZNetV2
```

编译时需要把下面三个目录加入搜索路径：

| 路径 | 作用 |
| --- | --- |
| `ZNetV2\source` | 主库 `Z.*.pas` + `Z.Define.inc`（**必须是 ReplaceCode 替换版**，见 01/07） |
| `ZNetV2\source\sec` | 副库 `sec.*.pas`（可选，需要“内置副库/去外部依赖”时引用） |
| `ZNetV2\binary\dll` | 动态库 `zDB2` 等（用到 ZDB2 外部引擎/加密 DLL 时带上） |

> **不要**把母体 `<core-lib>` 或 `<core-lib>\server` 等开发期目录加进搜索路径。V2 的发行树 `source\` 已经自足。
> 同样，**不要**去找 ICS / ICS9 / DIOCP / Indy / Synapse 这些旧网络接口——它们已经全部废弃，
> V2 唯一接口是 CrossSocket-FPC，入口就是 `Z.Net.PhysicsIO`。

## 2. FPC 3.2.2 命令行编译

```bat
set FPC=<Lazarus>\fpc\3.2.2\bin\x86_64-win64\fpc.exe
mkdir out
%FPC% -Mdelphi ^
  -FuZNetV2\source -FuZNetV2\source\sec ^
  -FiZNetV2\source ^
  -FUout -oHelloServer.exe HelloServer.lpr
```

- `-Mdelphi`：与 `Z.Define.inc` 里的 `{$MODE delphi}` 一致；FPC 下 `Z.Define.inc` 会自动再做一次模式设定。
- `-FUout`：输出目录**必须先存在**，否则 FPC 在泛型单元编译时会报 `I/O error: File not open`。
- 如果只编主库，可去掉 `-FuZNetV2\source\sec`。

## 3. Lazarus（lazbuild）

`lazbuild` 不吃裸 `-Fu` / `-Fi`，统一用 `--opt=` 传：

```bat
<Lazarus>\lazbuild.exe --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec ^
  --opt=-FiZNetV2\source ^
  ZNetV2\demos\lazarus\ZNet_Demo\_1400_HelloServer\_1400_HelloServer.lpi
```

- `.lpi` 只有默认构建模式；加 `--bm=Release` 会被 `lazbuild` 拒绝（`invalid build mode "Release"`）。
- 图形 Demo 目录原始 Demo 的 `.lpi` 带 `<core-lib>` 绝对搜索路径；本仓库的 Demo 已把旧网络单元引用改为 `Z.Net.PhysicsIO`，
  外部编译时用 `--opt=-Fu` 指向仓库的 `source`、`source\sec` 即可。

## 4. Delphi 37.0

1. 打开 `demos\delphi\ZNet_Demo\_1400_HelloServer\_1400_HelloServer.dproj`；
2. 确认搜索路径包含 `..\..\..\source`、`..\..\..\source\sec`、`..\..\Common`；
3. 编译即可（`dcc32` 编译约 23.7 万行、4.6 秒左右，产出 5.9 MB exe）。

命令行示例：

```bat
"<ProgramFiles>\Embarcadero\Studio\37.0\bin\dcc32.exe" ^
  -Eout -NSSystem -NUout -UZNetV2\source;ZNetV2\source\sec ^
  -IZNetV2\source ^
  ZNetV2\demos\delphi\ZNet_Demo\_1400_HelloServer\_1400_HelloServer.dpr
```

## 5. 最小可用的服务端 / 客户端

V2 只用一个门面单元：`Z.Net.PhysicsIO`。它把 `TPhysicsServer` / `TPhysicsClient` 别名到
`TZNet_Server_FP_CrossSocket` / `TZNet_Client_FP_CrossSocket`（CrossSocket-FPC 的 IOCP/epoll 实现），
所以业务代码不需要认识任何底层 socket 单元。

服务端骨架（节选自 `demos\lazarus\ZNet_Demo\_1400_HelloServer`）：

```pascal
uses
  Z.Core, Z.Status, Z.Net, Z.Notify, Z.Net.PhysicsIO;

type
  TMyService = class(TZNet_Server)
  public
    constructor Create; override;
  end;

constructor TMyService.Create;
begin
  inherited Create;
  CListenPort := 9820;      // 每对 Demo 从 9820 起、+10 递增
  CMaxLink := 10000;
end;
```

客户端骨架：

```pascal
uses
  Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO;

var
  Client: TPhysicsClient;
begin
  Client := TPhysicsClient.Create(9820, '127.0.0.1', true);
  // Client.SendConsoleCmd / Client.SendDirectConsoleCmd('hello', ...)
end;
```

完整流程（连接、握手、鉴权、心跳、双通道、序列包）见 [03 网络内核](03-Network.md)。

## 6. 先跑起来：HelloServer / HelloClient

```bat
:: 终端 A：启动服务端
ZNetV2\demos\lazarus\ZNet_Demo\_1400_HelloServer\_1400_HelloServer.exe
:: 终端 B：启动客户端
ZNetV2\demos\lazarus\ZNet_Demo\_1401_HelloClient\_1401_HelloClient.exe
```

默认监听 `9820`。客户端在终端里打印连接日志；服务端窗口显示连接数、收发字节数。客户端退出后服务端自动清理连接。
更多 Demo 的编号和用途见 [08 Demo 向导](08-Demos.md)。

## 7. 运行时注意

- 单进程不要同时起多个 Demo 使用同一端口；端口冲突时换 `CListenPort`（约定 +10 递增，如 9830、9840）。
- 服务端与客户端都依赖 `Z.Core` 的启动初始化：`Z.Core` 单元初始化段会启动调度器；
  不要自己 `Init`/`UnInit` 多次。
- 用到 ZDB2 外部 DLL 时把 `binary\dll` 复制到 exe 同目录（或加入 PATH）。