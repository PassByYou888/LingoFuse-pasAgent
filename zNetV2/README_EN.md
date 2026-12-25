# ZNetV2

> **Development philosophy: human-centered, AI-assisted.** All of Lao Zhang's projects follow this principle: without AI, people can still competently take over and continue the existing development. For example, you can take a repository's code and carry on development completely independently of AI, relying on the source code, documentation and standard engineering workflows; AI is a force that accelerates development, not a barrier to taking over a project.

Second-generation Z-series networking and distributed application kernel — pure Pascal, supports both Delphi and Free Pascal (Lazarus).

**ZNetV2 has exactly one network interface: CrossSocket-FPC.** ICS, ICS9, DIOCP, Indy, Synapse and the old CrossSocket driver are all deprecated and replaced by CrossSocket-FPC.

CrossSocket-FPC is the network interface specifically optimized and customized for ZNetV2; its new backend covers all FPC versions, and its core underlayer has been deeply optimized. Its network component architecture is designed for 100,000 concurrent connections: on event-driven backends such as Windows IOCP and Linux epoll, reaching 100,000 connections is possible at the interface level. But 100,000 is a theoretical load figure, not a real-world ceiling — an actual machine cannot pull that many, and a typical machine is doing well to hold a few thousand concurrent connections steadily, even with heavy parallelism and connections spread out; the real ceiling is limited by CPU processing and load capacity, memory, disk and storage, and other hardware conditions.

For that reason V2 must be built with the replacement `Z.Define.inc` (see below), which removes the old interface switches and keeps only `PhysicsIO_On_FPC_CrossSocket`.

---

## Single network interface

CrossSocket-FPC selects its event-driven backend by host platform: IOCP on Windows, epoll on Linux, kqueue on BSD and macOS, with one source base and one behavior. This interface is a customized implementation optimized for ZNetV2, and its network component architecture supports a theoretical load of 100,000 concurrent connections, while the real per-machine capacity still depends on CPU, memory, storage and other hardware conditions. Application code never touches the platform driver directly; it reaches the network through the `Z.Net.PhysicsIO` facade.

```mermaid
flowchart TD
    App["Application: Z.Net / C4 / ZDB2 / FS3"] --> Facade["Z.Net.PhysicsIO facade"]
    Facade --> CS["CrossSocket-FPC single network interface"]
    CS --> Win["Windows: IOCP"]
    CS --> Linux["Linux: epoll"]
    CS --> BSD["BSD / macOS: kqueue"]
```

---

## Repository layout

At the repository root, `source\` is the primary library (Z.*.pas, the replacement Z.Define.inc and include_path.txt), while `source\sec\` is the secondary library sec.*.pas, generated from ZNetV2_Secondary_Model.OX2 by PRP and usable either standalone or embedded in a main program; how it hooks into the Pascal naming-rewrite workflow is described in “Secondary library (`sec.*`) and the Pascal naming-rewrite workflow” below.

The remaining directories are: `binary\` holds runtime libraries (`dll\`) and notes; `convoy\` holds the legacy ZNet → ZNetV2 source migration tools; `fp_compiler_test\` holds FPC compiler self-test projects; `demos\` is split into `delphi\` (from drive S) and `lazarus\` (from drive Q), each with 96 ZNet_Demo projects and 16 CrossScoket_Demo projects; `docs\` contains 11 systematic documents entered through [`docs/README.md`](docs/README.md). The root also carries `LICENSE` (MIT), `llms.txt` and the bilingual home pages.

---

## Secondary library (`sec.*`) and the Pascal naming-rewrite workflow

`source\sec\` is the secondary library: a copy of the primary `Z.*` tree renamed wholesale to `sec.*` by one model, with unit names, `uses` clauses and includes switched in sync while the primary `Z.*` files stay untouched. It can therefore be compiled or packaged on its own, embedded in a main program, and coexist with the primary library in the same process. This capability is tied directly to the Z-series **Pascal naming-rewrite workflow**, implemented by PascalUnitRewriteTool (`PascalRewriteModel.exe` GUI modeler, `PascalRewriteModelCli.exe` command-line modeler, `PRP.exe` batch rewriter, with `Z.Pascal_Code_Tool.pas` as the core engine). It reads an `.OX2` model with three rule streams — Unit (file and unit renames), Pattern (Pascal symbol renames) and Custom (suffix-matched text replacements) — and rewrites a whole Pascal source tree; the secondary library here is the product of `ZNetV2_Secondary_Model.OX2` (280 Unit rules plus 47 Pattern rules).

For a project built on ZNet, the normal path is: develop against the primary `Z.*` library first; when the project should drop the primary dependency or statically embed it, build a rewrite model that turns its `Z.*` references into `sec.*` and run PRP, so the project depends on `sec.*` (the ZNet secondary library) instead of `Z.*`. After that, the primary and secondary libraries can be merged into one Pascal project: rewritten code uses only `sec.*`, modules still on the primary library keep `Z.*`, the two namespaces do not collide and coexist in one process, and the networking and distributed runtime ends up statically compiled into a single executable. LingoFuse is the example: it normally ships as a dynamic library with a C ABI for other languages, while in the Pascal ecosystem rewriting its ZNetV2 dependency to `sec.*` lets it skip the dynamic library and embed the runtime statically. This workflow is limited to the Pascal ecosystem (Delphi, FPC, Lazarus), because rewriting operates on Pascal units, `uses` clauses, includes and identifiers; other languages such as C#, Python, Go and C++ have no such source-level rewrite path and still have to go through the LingoFuse dynamic library C ABI.

```mermaid
flowchart TD
    A["ZNet-based project (uses Z.*)"] --> B["PascalUnitRewriteTool model: Z.* to sec.*"]
    B --> C["PRP.exe rewrites the project source"]
    C --> D["Project now depends on sec.* (ZNet secondary library)"]
    D --> E["Primary and secondary libraries merged into one Pascal project"]
    E --> F["Statically built into the executable, no dynamic library"]
```

See [`docs/10-Secondary-Library.md`](docs/10-Secondary-Library.md) for the full explanation, workflow steps and boundaries (Chinese).

---

## Quick start

Add `source\` (and optionally `source\sec\`) to the compiler search path and reach the network only through `Z.Net.PhysicsIO`. The FPC 3.2.2 command line below assumes `fpc` is on PATH (otherwise substitute the full path to your local fpc.exe):

```bat
mkdir out
fpc -Mdelphi -FuZNetV2\source -FuZNetV2\source\sec -FiZNetV2\source -FUout -oHello.exe Hello.lpr
```

For Lazarus use `lazbuild --opt=-FuZNetV2\source --opt=-FuZNetV2\source\sec --opt=-FiZNetV2\source xxx.lpi`; for Delphi 37.0 just add `source` and `source\sec` to the search path. See [`docs/02-QuickStart.md`](docs/02-QuickStart.md) for details.

```pascal
uses Z.Core, Z.Status, Z.Net, Z.Net.PhysicsIO;   // the only physical network facade: TPhysicsServer / TPhysicsClient
```

---

## About `Z.Define.inc`

The mother-tree `Z.Define.inc` still carries the old multi-interface switches (ICS / ICS9 / DIOCP / Synapse / old CrossSocket …) and must not be used for V2. V2 uses the replacement edition in the CodeBuilder directory `ZNetV2_ReplaceCode\Z.Define.inc`: the legacy interface switches are removed and the network interface is unified on `PhysicsIO_On_FPC_CrossSocket`. The accompanying `Z.Net.PhysicsIO.pas` aliases `TPhysicsServer / TPhysicsClient` to `TZNet_Server_FP_CrossSocket / TZNet_Client_FP_CrossSocket`. `source\Z.Define.inc` in this repository is that replacement edition (placed by CodeBuilder Rule_13). See [`docs/01-Overview.md`](docs/01-Overview.md) and [`docs/07-Tools-Migration.md`](docs/07-Tools-Migration.md) for details and self-check commands.

---

## Documentation (Chinese)

The eleven documents in `docs\` are, in order: [01 Overview](docs/01-Overview.md) explains how V2 relates to legacy ZNet and what the repository contains; [02 Quick Start](docs/02-QuickStart.md) covers compilation and a minimal example; [03 Network Kernel](docs/03-Network.md) describes the command model and channel mechanisms; [04 C4 Cluster Framework](docs/04-C4.md) covers service registration and distributed computing; [05 ZDB2 & FS3](docs/05-ZDB2-FS3.md) documents storage and the distributed file system; [06 Core Runtime](docs/06-Core-Runtime.md) walks through startup flow and threading facilities; [07 Toolchain & Migration](docs/07-Tools-Migration.md) records CodeBuilder and migration tool usage; [08 Demo Guide](docs/08-Demos.md) explains how demo projects are organized and run; [09 FAQ](docs/09-FAQ.md) collects common issues and troubleshooting; [10 Secondary Library and the Pascal Naming-Rewrite Workflow](docs/10-Secondary-Library.md) explains the `sec.*` secondary library, project rewriting and static embedding as a whole system. The entry point for all of them is [`docs/README.md`](docs/README.md).

---

## Legacy documentation

All 27 Chinese PDFs, the English manual and both READMEs from the old `ZNet` repository have been rewritten for V2 and merged into `docs\`; the mapping is listed in [`docs/README.md`](docs/README.md). Legacy interface usage is treated as deprecated and replaced by CrossSocket-FPC.

---

## Copyright and license

The network runtime source, documentation, demos and packaging in this repository were written by Lao Zhang (PassByYou888) and are released under the **MIT License** in [`LICENSE`](LICENSE) (Copyright (c) 2026 Lao Zhang). CrossSocket-FPC is an independent rewrite by Lao Zhang from scratch after borrowing the design ideas of the older Delphi CrossSocket, with the original author's consent; it is released under Lao Zhang's MIT license and does not inherit the reference repository's LGPL-3.0. Keep the copyright and license notices when redistributing.

`source/` contains the following third-party or historically attributed components (some file headers were normalised to LaoZhang MIT during packaging, which does not change their original ownership): `Z.Delphi.JsonDataObjects.pas` (JsonDataObjects, MIT, Copyright (c) 2015-2016 Andreas Hausladen); `Z.MD5.pas` and its assembly (Peter Sawatzki / Maxim Masiutin, MPL-2.0 or LGPL-3.0-or-later dual license); Blowfish (mbed TLS port, Apache-2.0, ARM Limited); Serpent (official reference port; no explicit upstream license text attached, residual risk); `Z.AES.pas` (historical attribution: EldoS / Alexander Ionov) and `Z.Int128.pas` (historical attribution: eStreamSoftware/delphi-int128). These components remain under their original licenses; keep their attributions and license notices.

The third-party native DLLs bundled in `binary/` include jemalloc (BSD-2-Clause), mimalloc (MIT, Microsoft), Snappy (BSD-3-Clause) and tcmalloc (source to be verified: Google tcmalloc is Apache-2.0, gperftools is BSD-3-Clause). They are not original to this repository; before redistribution, verify the actual DLL provenance and include/retain the corresponding license texts. This project is provided "as is", without patent or title warranties.

---

## Dependencies

- This repository is a standalone project and declares no mandatory dependency on other repositories in the family; toolchains, third-party components, models and other build/runtime requirements are described in the corresponding sections above.

---

## Technology Systems

Classified by source files:

- Server stack: Network & I/O Engine (S03), Classic ZNet Networking (S04), C4 Server (S05), Server VM (S06)
- Core Library (S01)
- Object Data & Storage (S02)
- Script Engine & Pascal VM (S08)

---

## Code Statistics

- Code lines (non-empty, non-comment): 770,242
- Physical lines: 962,109
- Code files: 1,030
- Language breakdown: Pascal 767,940 (99.7%); Shell/Bat/PS 1,310 (0.2%); ASM 830 (0.1%); Python 162 (0.0%)
- Counting rules: code lines are non-empty, non-comment lines; binaries and form/project descriptor files are excluded.

---

## Hypothetical AI Regeneration Cost Estimate

> Note: This repository was not necessarily written entirely by AI; much of the code may be human-written. The figures below are only a hypothetical budget for regenerating the entire codebase with AI from scratch, not actual expenses. Based on December 2026 API list prices (1 USD ≈ 7.1 CNY), assuming daytime work (no DeepSeek off-peak discount) and, based on statistical estimates, an average of 3 or more failed attempts per project; here we conservatively assume 3 failures (1 success + 3 failed retries = 4 attempts in total), with 5x source tokens for input and 2x for output per attempt, excluding caching and Batch discounts.
>
> No project is conjured out of thin air: every project is built through repeated failures, setbacks, and retries, which is the normal way an AI agent develops software. Before agents and the AI era became mainstream, the author also frequently overturned his own designs and architectures; each overturn was a step forward, and each overturn meant starting over from scratch. Traces of this evolution can be seen in projects such as ZServer4D and in the path from ZNet to ZNetV2.

- Source size: about 9,490,075 tokens (estimated at 3.34 characters/token)
- Estimated token consumption: about 189,801,500 input tokens, about 75,920,600 output tokens
- DeepSeek (deepseek-v4-pro daytime): about ¥3,758 ($529)
- Claude (Claude Sonnet 5.5/5.6): about ¥8,086 ($1,139)
- GPT (GPT-6.2 Sol): about ¥8,086 ($1,139)

---

## All demo screenshots

Every visual demo under `demos\` is collected here: 107 Delphi screenshots (91 in `ZNet_Demo` + 16 in `CrossScoket_Demo`) and 112 Lazarus screenshots (96 in `ZNet_Demo` + 16 in `CrossScoket_Demo`), 219 in total, all stored as quality-50 JPG files under `demos/screenshots/`. On the Delphi side five console tools (`_1493_EchoProbe`, `_1493_LoadServer`, `_1493_LoadClient`, `_1494_LinkTest`, `_1496_NetProbe`), two test-only directories (`_1488_DigestCoreTest` under `_1488_ParallelDigest`, `_1490_PatchCoreTest` under `_1490_SyncCore`) and one script-only directory (`_1494_CrossPlatformLab`) have no window to capture; their Lazarus counterparts are windowed and therefore appear in the Lazarus gallery.

### Delphi · ZNet_Demo (91)

**`_1400_HelloServer` — ZNet command bench (server): listens on 9820 and exercises six command types with a live log**

![delphi _1400_HelloServer](demos/screenshots/delphi/_1400_HelloServer_screen.jpg)

**`_1400_ZNetSuite` — ZNet suite: one ordinary window tying together commands, streams, files and sessions**

![delphi _1400_ZNetSuite](demos/screenshots/delphi/_1400_ZNetSuite_screen.jpg)

**`_1401_HelloClient` — ZNet command bench (client): connects to port 9820 and sends each command type with round-trip results**

![delphi _1401_HelloClient](demos/screenshots/delphi/_1401_HelloClient_screen.jpg)

**`_1402_FileServer` — Double-tunnel file service (server): separate control and data tunnels serving files from a shared folder**

![delphi _1402_FileServer](demos/screenshots/delphi/_1402_FileServer_screen.jpg)

**`_1403_FileClient` — Double-tunnel file service (client): pulls files from the 1402 server and shows progress**

![delphi _1403_FileClient](demos/screenshots/delphi/_1403_FileClient_screen.jpg)

**`_1404_ChunkServer` — Big-stream receiving bench (server): receives large streams and tracks fragment arrival**

![delphi _1404_ChunkServer](demos/screenshots/delphi/_1404_ChunkServer_screen.jpg)

**`_1405_ChunkClient` — Big-stream sending bench (client): sends large streams in fragments to the 1404 server**

![delphi _1405_ChunkClient](demos/screenshots/delphi/_1405_ChunkClient_screen.jpg)

**`_1406_RadioServer` — Broadcast bench (server): broadcasts messages to online clients and counts delivery**

![delphi _1406_RadioServer](demos/screenshots/delphi/_1406_RadioServer_screen.jpg)

**`_1407_RadioClient` — Broadcast bench (client): connects to the 1406 server and receives broadcasts**

![delphi _1407_RadioClient](demos/screenshots/delphi/_1407_RadioClient_screen.jpg)

**`_1408_CodecServer` — Structured field codec bench (server): encodes and decodes Z.DFE fields and echoes them back**

![delphi _1408_CodecServer](demos/screenshots/delphi/_1408_CodecServer_screen.jpg)

**`_1409_CodecClient` — Structured field codec bench (client): builds structured fields, sends them to 1408 and shows decoded results**

![delphi _1409_CodecClient](demos/screenshots/delphi/_1409_CodecClient_screen.jpg)

**`_1410_BenchServer` — Latency bench (server): answers requests and tracks round-trip latency**

![delphi _1410_BenchServer](demos/screenshots/delphi/_1410_BenchServer_screen.jpg)

**`_1411_BenchClient` — Latency bench (client): continuously sends requests to 1410 and measures latency distribution**

![delphi _1411_BenchClient](demos/screenshots/delphi/_1411_BenchClient_screen.jpg)

**`_1412_BufferServer` — Complete-buffer bench (server): demonstrates the CompleteBuffer whole-buffer receive mode**

![delphi _1412_BufferServer](demos/screenshots/delphi/_1412_BufferServer_screen.jpg)

**`_1413_BufferClient` — Complete-buffer bench (client): sends whole buffers to 1412 and checks acknowledgements**

![delphi _1413_BufferClient](demos/screenshots/delphi/_1413_BufferClient_screen.jpg)

**`_1414_SessionServer` — Multi-session router (server): manages sessions and routes messages to the chosen target**

![delphi _1414_SessionServer](demos/screenshots/delphi/_1414_SessionServer_screen.jpg)

**`_1415_SessionClient` — Multi-session router (client): opens multiple sessions and verifies targeted messages**

![delphi _1415_SessionClient](demos/screenshots/delphi/_1415_SessionClient_screen.jpg)

**`_1416_StreamServer` — Telemetry subscription bench (server): pushes telemetry streams to subscribers**

![delphi _1416_StreamServer](demos/screenshots/delphi/_1416_StreamServer_screen.jpg)

**`_1417_StreamClient` — Telemetry subscription bench (client): subscribes and receives telemetry pushed by 1416**

![delphi _1417_StreamClient](demos/screenshots/delphi/_1417_StreamClient_screen.jpg)

**`_1418_PushServer` — Server push bench (server): pushes messages to connected clients**

![delphi _1418_PushServer](demos/screenshots/delphi/_1418_PushServer_screen.jpg)

**`_1419_PushClient` — Server push bench (client): connects to 1418 and receives server-initiated pushes**

![delphi _1419_PushClient](demos/screenshots/delphi/_1419_PushClient_screen.jpg)

**`_1420_StableServer` — Stable session bench (server): demonstrates session retention and recovery after disconnects**

![delphi _1420_StableServer](demos/screenshots/delphi/_1420_StableServer_screen.jpg)

**`_1421_StableClient` — Stable session bench (client): simulates drops and reconnects and verifies session retention**

![delphi _1421_StableClient](demos/screenshots/delphi/_1421_StableClient_screen.jpg)

**`_1422_C4Server` — C4 service host (server): starts the C4 service host and registers services**

![delphi _1422_C4Server](demos/screenshots/delphi/_1422_C4Server_screen.jpg)

**`_1423_C4Client` — C4 client console: connects to C4 services, lists them and invokes them**

![delphi _1423_C4Client](demos/screenshots/delphi/_1423_C4Client_screen.jpg)

**`_1424_PoolServer` — C4 service pool host (server): pools multiple C4 services behind one endpoint**

![delphi _1424_PoolServer](demos/screenshots/delphi/_1424_PoolServer_screen.jpg)

**`_1425_PoolClient` — C4 pool client: selects and calls services from the C4 service pool**

![delphi _1425_PoolClient](demos/screenshots/delphi/_1425_PoolClient_screen.jpg)

**`_1426_NatServer` — XNAT rendezvous (public side): public meeting point that relays connections from the mapped side**

![delphi _1426_NatServer](demos/screenshots/delphi/_1426_NatServer_screen.jpg)

**`_1427_NatClient` — XNAT mapped side (behind NAT): maps a private service to the public rendezvous**

![delphi _1427_NatClient](demos/screenshots/delphi/_1427_NatClient_screen.jpg)

**`_1428_C4NatServer` — Private-network command gateway (public side): relays C4 commands into the private network over XNAT**

![delphi _1428_C4NatServer](demos/screenshots/delphi/_1428_C4NatServer_screen.jpg)

**`_1429_C4NatClient` — Private-network command gateway (private side): executes C4 commands relayed from the public side**

![delphi _1429_C4NatClient](demos/screenshots/delphi/_1429_C4NatClient_screen.jpg)

**`_1430_JobServer` — Remote job queue (worker side): receives and executes dispatched remote jobs**

![delphi _1430_JobServer](demos/screenshots/delphi/_1430_JobServer_screen.jpg)

**`_1431_JobClient` — Remote job queue (dispatch side): dispatches jobs to workers and collects results**

![delphi _1431_JobClient](demos/screenshots/delphi/_1431_JobClient_screen.jpg)

**`_1432_MetricServer` — C4 metrics bench (server): collects and summarises runtime metrics**

![delphi _1432_MetricServer](demos/screenshots/delphi/_1432_MetricServer_screen.jpg)

**`_1433_MetricClient` — C4 metrics bench (client): reports to 1432 and views the metrics**

![delphi _1433_MetricClient](demos/screenshots/delphi/_1433_MetricClient_screen.jpg)

**`_1434_AlertServer` — C4 alert bench (server): receives and distributes alerts**

![delphi _1434_AlertServer](demos/screenshots/delphi/_1434_AlertServer_screen.jpg)

**`_1435_AlertClient` — C4 alert bench (client): sends alerts to 1434 and views them**

![delphi _1435_AlertClient](demos/screenshots/delphi/_1435_AlertClient_screen.jpg)

**`_1436_PresenceServer` — C4 presence bench (server): maintains the online member list**

![delphi _1436_PresenceServer](demos/screenshots/delphi/_1436_PresenceServer_screen.jpg)

**`_1437_PresenceClient` — C4 presence bench (client): registers presence and views the member list**

![delphi _1437_PresenceClient](demos/screenshots/delphi/_1437_PresenceClient_screen.jpg)

**`_1438_WatchServer` — C4 water-mark watchdog (server): watches thresholds and records triggers**

![delphi _1438_WatchServer](demos/screenshots/delphi/_1438_WatchServer_screen.jpg)

**`_1439_WatchClient` — C4 water-mark watchdog (client): connects to 1438 and views levels and triggers**

![delphi _1439_WatchClient](demos/screenshots/delphi/_1439_WatchClient_screen.jpg)

**`_1440_AuditServer` — C4 audit station (server): receives inspection results and builds reports**

![delphi _1440_AuditServer](demos/screenshots/delphi/_1440_AuditServer_screen.jpg)

**`_1441_AuditClient` — C4 audit station (client): submits inspection items and views reports**

![delphi _1441_AuditClient](demos/screenshots/delphi/_1441_AuditClient_screen.jpg)

**`_1442_RandServer` — C4 number issuer (server): hands out incrementing numbers**

![delphi _1442_RandServer](demos/screenshots/delphi/_1442_RandServer_screen.jpg)

**`_1443_RandClient` — C4 number issuer (client): takes numbers from 1442 and verifies them**

![delphi _1443_RandClient](demos/screenshots/delphi/_1443_RandClient_screen.jpg)

**`_1444_ConfServer` — C4 configuration centre (server): stores and distributes configuration**

![delphi _1444_ConfServer](demos/screenshots/delphi/_1444_ConfServer_screen.jpg)

**`_1445_ConfClient` — C4 configuration centre (client): reads and updates configuration**

![delphi _1445_ConfClient](demos/screenshots/delphi/_1445_ConfClient_screen.jpg)

**`_1446_AliasServer` — C4 name book (server): maintains name-to-address mappings**

![delphi _1446_AliasServer](demos/screenshots/delphi/_1446_AliasServer_screen.jpg)

**`_1447_AliasClient` — C4 name book (client): registers and resolves names**

![delphi _1447_AliasClient](demos/screenshots/delphi/_1447_AliasClient_screen.jpg)

**`_1448_KVServer` — C4 small data store (server): provides key-value access**

![delphi _1448_KVServer](demos/screenshots/delphi/_1448_KVServer_screen.jpg)

**`_1449_KVClient` — C4 small data store (client): reads and writes keys and shows results**

![delphi _1449_KVClient](demos/screenshots/delphi/_1449_KVClient_screen.jpg)

**`_1450_LogServer` — C4 log pool (server): collects client logs**

![delphi _1450_LogServer](demos/screenshots/delphi/_1450_LogServer_screen.jpg)

**`_1451_LogClient` — C4 log pool (client): writes logs to 1450**

![delphi _1451_LogClient](demos/screenshots/delphi/_1451_LogClient_screen.jpg)

**`_1452_AccServer` — C4 account desk (server): registers and verifies accounts**

![delphi _1452_AccServer](demos/screenshots/delphi/_1452_AccServer_screen.jpg)

**`_1453_AccClient` — C4 account desk (client): registers, logs in and shows account state**

![delphi _1453_AccClient](demos/screenshots/delphi/_1453_AccClient_screen.jpg)

**`_1454_DirServer` — C4 service directory (server): publishes and queries the service directory**

![delphi _1454_DirServer](demos/screenshots/delphi/_1454_DirServer_screen.jpg)

**`_1455_DirClient` — C4 service directory (client): browses the service directory**

![delphi _1455_DirClient](demos/screenshots/delphi/_1455_DirClient_screen.jpg)

**`_1456_ChestServer` — C4 file chest (server): stores and serves files**

![delphi _1456_ChestServer](demos/screenshots/delphi/_1456_ChestServer_screen.jpg)

**`_1457_ChestClient` — C4 file chest (client): uploads, downloads and browses files**

![delphi _1457_ChestClient](demos/screenshots/delphi/_1457_ChestClient_screen.jpg)

**`_1458_GateServer` — C4 gate (server): checks credentials and grants access**

![delphi _1458_GateServer](demos/screenshots/delphi/_1458_GateServer_screen.jpg)

**`_1459_GateClient` — C4 gate (client): requests access and shows the authentication result**

![delphi _1459_GateClient](demos/screenshots/delphi/_1459_GateClient_screen.jpg)

**`_1460_SweepServer` — C4 chest sweep (server): cleans file chests by policy**

![delphi _1460_SweepServer](demos/screenshots/delphi/_1460_SweepServer_screen.jpg)

**`_1461_SweepClient` — C4 chest sweep (client): triggers cleanup and shows statistics**

![delphi _1461_SweepClient](demos/screenshots/delphi/_1461_SweepClient_screen.jpg)

**`_1462_SweepStaffServer` — C4 staff sweep (server): removes expired staff records**

![delphi _1462_SweepStaffServer](demos/screenshots/delphi/_1462_SweepStaffServer_screen.jpg)

**`_1463_SweepStaffClient` — C4 staff sweep (client): triggers staff cleanup and shows results**

![delphi _1463_SweepStaffClient](demos/screenshots/delphi/_1463_SweepStaffClient_screen.jpg)

**`_1464_TransitServer` — C4 transit station (server): relays and buffers data between peers**

![delphi _1464_TransitServer](demos/screenshots/delphi/_1464_TransitServer_screen.jpg)

**`_1465_TransitClient` — C4 transit station (client): sends and receives through 1464**

![delphi _1465_TransitClient](demos/screenshots/delphi/_1465_TransitClient_screen.jpg)

**`_1466_FastCopyServer` — C4 fast-copy share (server): shared file source supporting fast copy**

![delphi _1466_FastCopyServer](demos/screenshots/delphi/_1466_FastCopyServer_screen.jpg)

**`_1467_FastCopyClient` — C4 fast-copy share (client): copies files quickly from the shared source**

![delphi _1467_FastCopyClient](demos/screenshots/delphi/_1467_FastCopyClient_screen.jpg)

**`_1474_BigBoxServer` — C4 big-box drop (server): receives large item fragments and stores them**

![delphi _1474_BigBoxServer](demos/screenshots/delphi/_1474_BigBoxServer_screen.jpg)

**`_1475_BigBoxClient` — C4 big-box drop (client): uploads large items and shows fragment progress**

![delphi _1475_BigBoxClient](demos/screenshots/delphi/_1475_BigBoxClient_screen.jpg)

**`_1476_LogHubServer` — C4 log hub (server): aggregates logs from multiple sources**

![delphi _1476_LogHubServer](demos/screenshots/delphi/_1476_LogHubServer_screen.jpg)

**`_1477_LogHubClient` — C4 log hub (viewer): connects to 1476 and views aggregated logs**

![delphi _1477_LogHubClient](demos/screenshots/delphi/_1477_LogHubClient_screen.jpg)

**`_1478_ConfigHubServer` — C4 config hub (server): distributes configuration centrally**

![delphi _1478_ConfigHubServer](demos/screenshots/delphi/_1478_ConfigHubServer_screen.jpg)

**`_1479_ConfigHubClient` — C4 config hub (console): edits and publishes configuration**

![delphi _1479_ConfigHubClient](demos/screenshots/delphi/_1479_ConfigHubClient_screen.jpg)

**`_1480_JobQueueServer` — C4 job queue (server): queues and schedules jobs**

![delphi _1480_JobQueueServer](demos/screenshots/delphi/_1480_JobQueueServer_screen.jpg)

**`_1481_JobQueueClient` — C4 job queue (console): submits and views jobs**

![delphi _1481_JobQueueClient](demos/screenshots/delphi/_1481_JobQueueClient_screen.jpg)

**`_1482_QuotaServer` — C4 quota limiter (server): admits or rejects traffic by quota**

![delphi _1482_QuotaServer](demos/screenshots/delphi/_1482_QuotaServer_screen.jpg)

**`_1483_QuotaClient` — C4 quota limiter (console): exercises quotas and shows the outcome**

![delphi _1483_QuotaClient](demos/screenshots/delphi/_1483_QuotaClient_screen.jpg)

**`_1484_ImageStation` — C4 image station (server): distributes image files**

![delphi _1484_ImageStation](demos/screenshots/delphi/_1484_ImageStation_screen.jpg)

**`_1485_ImageClient` — C4 image station (downloader): downloads images from 1484**

![delphi _1485_ImageClient](demos/screenshots/delphi/_1485_ImageClient_screen.jpg)

**`_1486_LeaseLockServer` — C4 lease lock (server): issues and renews leases**

![delphi _1486_LeaseLockServer](demos/screenshots/delphi/_1486_LeaseLockServer_screen.jpg)

**`_1487_LeaseLockClient` — C4 lease lock (client): acquires, renews and releases leases**

![delphi _1487_LeaseLockClient](demos/screenshots/delphi/_1487_LeaseLockClient_screen.jpg)

**`_1488_DigestServer` — C4 parallel digest (server): accepts digest jobs and returns results**

![delphi _1488_DigestServer](demos/screenshots/delphi/_1488_DigestServer_screen.jpg)

**`_1489_DigestClient` — C4 parallel digest (client): submits digest jobs and verifies results**

![delphi _1489_DigestClient](demos/screenshots/delphi/_1489_DigestClient_screen.jpg)

**`_1490_SyncServer` — C4 incremental sync (source side): serves incremental changes**

![delphi _1490_SyncServer](demos/screenshots/delphi/_1490_SyncServer_screen.jpg)

**`_1491_SyncClient` — C4 incremental sync (target side): pulls and applies incremental changes**

![delphi _1491_SyncClient](demos/screenshots/delphi/_1491_SyncClient_screen.jpg)

**`_1492_DualMain` — Dual main threads: runs a whole ZNet stack on a second main thread in one process**

![delphi _1492_DualMain](demos/screenshots/delphi/_1492_DualMain_screen.jpg)

**`_1495_C4Templet` — C4 application template generator: picks registered classes and emits paste-ready template code**

![delphi _1495_C4Templet](demos/screenshots/delphi/_1495_C4Templet_screen.jpg)

**`_1497_FS3VaultServer` — C4 FS3 vault (server): FS3 network-drive storage service**

![delphi _1497_FS3VaultServer](demos/screenshots/delphi/_1497_FS3VaultServer_screen.jpg)

**`_1498_FS3VaultClient` — C4 FS3 vault (client): stores and retrieves files through 1497**

![delphi _1498_FS3VaultClient](demos/screenshots/delphi/_1498_FS3VaultClient_screen.jpg)

### Delphi · CrossScoket_Demo (16)

**`_1150_CrossSocketDemo` — CrossSocket scale lab: connection scaling demonstration**

![delphi _1150_CrossSocketDemo](demos/screenshots/delphi/_1150_CrossSocketDemo_screen.jpg)

**`_1151_CrossSocketEchoServer` — CrossSocket echo server: standalone process that receives and echoes data**

![delphi _1151_CrossSocketEchoServer](demos/screenshots/delphi/_1151_CrossSocketEchoServer_screen.jpg)

**`_1152_CrossSocketLoadClient` — CrossSocket load client: drives connection and traffic load against the echo server**

![delphi _1152_CrossSocketLoadClient](demos/screenshots/delphi/_1152_CrossSocketLoadClient_screen.jpg)

**`_1153_CrossSocketPayload` — Payload throughput bench: self-driven payload throughput in one process**

![delphi _1153_CrossSocketPayload](demos/screenshots/delphi/_1153_CrossSocketPayload_screen.jpg)

**`_1154_CrossSocketReconnect` — Reconnect bench: server, client and forced drops in one process**

![delphi _1154_CrossSocketReconnect](demos/screenshots/delphi/_1154_CrossSocketReconnect_screen.jpg)

**`_1155_CrossSocketLadder` — Ladder bench: raises the target step by step and observes the server**

![delphi _1155_CrossSocketLadder](demos/screenshots/delphi/_1155_CrossSocketLadder_screen.jpg)

**`_1156_CrossSocketTeardown` — Teardown speed bench: ramp up, hold, one CloseAll and timing**

![delphi _1156_CrossSocketTeardown](demos/screenshots/delphi/_1156_CrossSocketTeardown_screen.jpg)

**`_1156_MobileProbe` — Mobile target probe: windowed probe**

![delphi _1156_MobileProbe](demos/screenshots/delphi/_1156_MobileProbe_screen.jpg)

**`_1157_CrossSocketHandleLeak` — Handle and memory leak regression: build up, drop, repeat and check**

![delphi _1157_CrossSocketHandleLeak](demos/screenshots/delphi/_1157_CrossSocketHandleLeak_screen.jpg)

**`_1158_CrossPlatformLeakBoard` — Cross-platform leak board: compares connection and handle reclamation across platforms**

![delphi _1158_CrossPlatformLeakBoard](demos/screenshots/delphi/_1158_CrossPlatformLeakBoard_screen.jpg)

**`_1159_CrossSocketIdleClose` — Idle close bench: measures CloseAll to Shutdown latency**

![delphi _1159_CrossSocketIdleClose](demos/screenshots/delphi/_1159_CrossSocketIdleClose_screen.jpg)

**`_1160_CloseIdempotency` — Close idempotency: closes the same idle batch twice**

![delphi _1160_CloseIdempotency](demos/screenshots/delphi/_1160_CloseIdempotency_screen.jpg)

**`_1161_PortRefill` — Port readback: Listen(host, 0), read the system-assigned port and rebind**

![delphi _1161_PortRefill](demos/screenshots/delphi/_1161_PortRefill_screen.jpg)

**`_1162_EngineLifecycle` — Engine lifecycle: verifies whether Engine := nil really destroys the engine**

![delphi _1162_EngineLifecycle](demos/screenshots/delphi/_1162_EngineLifecycle_screen.jpg)

**`_1163_CrossSocketRebuild` — Rebuild cost: time to bring everything down and up again**

![delphi _1163_CrossSocketRebuild](demos/screenshots/delphi/_1163_CrossSocketRebuild_screen.jpg)

**`_1164_CrossSocketIntegrity` — Integrity check: sends a fixed pattern, echoes it back and compares every byte**

![delphi _1164_CrossSocketIntegrity](demos/screenshots/delphi/_1164_CrossSocketIntegrity_screen.jpg)

### Lazarus · ZNet_Demo (96)

**`_1400_HelloServer` — ZNet command bench (server): listens on 9820 and exercises six command types with a live log**

![lazarus _1400_HelloServer](demos/screenshots/lazarus/_1400_HelloServer_screen.jpg)

**`_1400_ZNetSuite` — ZNet suite: one ordinary window tying together commands, streams, files and sessions**

![lazarus _1400_ZNetSuite](demos/screenshots/lazarus/_1400_ZNetSuite_screen.jpg)

**`_1401_HelloClient` — ZNet command bench (client): connects to port 9820 and sends each command type with round-trip results**

![lazarus _1401_HelloClient](demos/screenshots/lazarus/_1401_HelloClient_screen.jpg)

**`_1402_FileServer` — Double-tunnel file service (server): separate control and data tunnels serving files from a shared folder**

![lazarus _1402_FileServer](demos/screenshots/lazarus/_1402_FileServer_screen.jpg)

**`_1403_FileClient` — Double-tunnel file service (client): pulls files from the 1402 server and shows progress**

![lazarus _1403_FileClient](demos/screenshots/lazarus/_1403_FileClient_screen.jpg)

**`_1404_ChunkServer` — Big-stream receiving bench (server): receives large streams and tracks fragment arrival**

![lazarus _1404_ChunkServer](demos/screenshots/lazarus/_1404_ChunkServer_screen.jpg)

**`_1405_ChunkClient` — Big-stream sending bench (client): sends large streams in fragments to the 1404 server**

![lazarus _1405_ChunkClient](demos/screenshots/lazarus/_1405_ChunkClient_screen.jpg)

**`_1406_RadioServer` — Broadcast bench (server): broadcasts messages to online clients and counts delivery**

![lazarus _1406_RadioServer](demos/screenshots/lazarus/_1406_RadioServer_screen.jpg)

**`_1407_RadioClient` — Broadcast bench (client): connects to the 1406 server and receives broadcasts**

![lazarus _1407_RadioClient](demos/screenshots/lazarus/_1407_RadioClient_screen.jpg)

**`_1408_CodecServer` — Structured field codec bench (server): encodes and decodes Z.DFE fields and echoes them back**

![lazarus _1408_CodecServer](demos/screenshots/lazarus/_1408_CodecServer_screen.jpg)

**`_1409_CodecClient` — Structured field codec bench (client): builds structured fields, sends them to 1408 and shows decoded results**

![lazarus _1409_CodecClient](demos/screenshots/lazarus/_1409_CodecClient_screen.jpg)

**`_1410_BenchServer` — Latency bench (server): answers requests and tracks round-trip latency**

![lazarus _1410_BenchServer](demos/screenshots/lazarus/_1410_BenchServer_screen.jpg)

**`_1411_BenchClient` — Latency bench (client): continuously sends requests to 1410 and measures latency distribution**

![lazarus _1411_BenchClient](demos/screenshots/lazarus/_1411_BenchClient_screen.jpg)

**`_1412_BufferServer` — Complete-buffer bench (server): demonstrates the CompleteBuffer whole-buffer receive mode**

![lazarus _1412_BufferServer](demos/screenshots/lazarus/_1412_BufferServer_screen.jpg)

**`_1413_BufferClient` — Complete-buffer bench (client): sends whole buffers to 1412 and checks acknowledgements**

![lazarus _1413_BufferClient](demos/screenshots/lazarus/_1413_BufferClient_screen.jpg)

**`_1414_SessionServer` — Multi-session router (server): manages sessions and routes messages to the chosen target**

![lazarus _1414_SessionServer](demos/screenshots/lazarus/_1414_SessionServer_screen.jpg)

**`_1415_SessionClient` — Multi-session router (client): opens multiple sessions and verifies targeted messages**

![lazarus _1415_SessionClient](demos/screenshots/lazarus/_1415_SessionClient_screen.jpg)

**`_1416_StreamServer` — Telemetry subscription bench (server): pushes telemetry streams to subscribers**

![lazarus _1416_StreamServer](demos/screenshots/lazarus/_1416_StreamServer_screen.jpg)

**`_1417_StreamClient` — Telemetry subscription bench (client): subscribes and receives telemetry pushed by 1416**

![lazarus _1417_StreamClient](demos/screenshots/lazarus/_1417_StreamClient_screen.jpg)

**`_1418_PushServer` — Server push bench (server): pushes messages to connected clients**

![lazarus _1418_PushServer](demos/screenshots/lazarus/_1418_PushServer_screen.jpg)

**`_1419_PushClient` — Server push bench (client): connects to 1418 and receives server-initiated pushes**

![lazarus _1419_PushClient](demos/screenshots/lazarus/_1419_PushClient_screen.jpg)

**`_1420_StableServer` — Stable session bench (server): demonstrates session retention and recovery after disconnects**

![lazarus _1420_StableServer](demos/screenshots/lazarus/_1420_StableServer_screen.jpg)

**`_1421_StableClient` — Stable session bench (client): simulates drops and reconnects and verifies session retention**

![lazarus _1421_StableClient](demos/screenshots/lazarus/_1421_StableClient_screen.jpg)

**`_1422_C4Server` — C4 service host (server): starts the C4 service host and registers services**

![lazarus _1422_C4Server](demos/screenshots/lazarus/_1422_C4Server_screen.jpg)

**`_1423_C4Client` — C4 client console: connects to C4 services, lists them and invokes them**

![lazarus _1423_C4Client](demos/screenshots/lazarus/_1423_C4Client_screen.jpg)

**`_1424_PoolServer` — C4 service pool host (server): pools multiple C4 services behind one endpoint**

![lazarus _1424_PoolServer](demos/screenshots/lazarus/_1424_PoolServer_screen.jpg)

**`_1425_PoolClient` — C4 pool client: selects and calls services from the C4 service pool**

![lazarus _1425_PoolClient](demos/screenshots/lazarus/_1425_PoolClient_screen.jpg)

**`_1426_NatServer` — XNAT rendezvous (public side): public meeting point that relays connections from the mapped side**

![lazarus _1426_NatServer](demos/screenshots/lazarus/_1426_NatServer_screen.jpg)

**`_1427_NatClient` — XNAT mapped side (behind NAT): maps a private service to the public rendezvous**

![lazarus _1427_NatClient](demos/screenshots/lazarus/_1427_NatClient_screen.jpg)

**`_1428_C4NatServer` — Private-network command gateway (public side): relays C4 commands into the private network over XNAT**

![lazarus _1428_C4NatServer](demos/screenshots/lazarus/_1428_C4NatServer_screen.jpg)

**`_1429_C4NatClient` — Private-network command gateway (private side): executes C4 commands relayed from the public side**

![lazarus _1429_C4NatClient](demos/screenshots/lazarus/_1429_C4NatClient_screen.jpg)

**`_1430_JobServer` — Remote job queue (worker side): receives and executes dispatched remote jobs**

![lazarus _1430_JobServer](demos/screenshots/lazarus/_1430_JobServer_screen.jpg)

**`_1431_JobClient` — Remote job queue (dispatch side): dispatches jobs to workers and collects results**

![lazarus _1431_JobClient](demos/screenshots/lazarus/_1431_JobClient_screen.jpg)

**`_1432_MetricServer` — C4 metrics bench (server): collects and summarises runtime metrics**

![lazarus _1432_MetricServer](demos/screenshots/lazarus/_1432_MetricServer_screen.jpg)

**`_1433_MetricClient` — C4 metrics bench (client): reports to 1432 and views the metrics**

![lazarus _1433_MetricClient](demos/screenshots/lazarus/_1433_MetricClient_screen.jpg)

**`_1434_AlertServer` — C4 alert bench (server): receives and distributes alerts**

![lazarus _1434_AlertServer](demos/screenshots/lazarus/_1434_AlertServer_screen.jpg)

**`_1435_AlertClient` — C4 alert bench (client): sends alerts to 1434 and views them**

![lazarus _1435_AlertClient](demos/screenshots/lazarus/_1435_AlertClient_screen.jpg)

**`_1436_PresenceServer` — C4 presence bench (server): maintains the online member list**

![lazarus _1436_PresenceServer](demos/screenshots/lazarus/_1436_PresenceServer_screen.jpg)

**`_1437_PresenceClient` — C4 presence bench (client): registers presence and views the member list**

![lazarus _1437_PresenceClient](demos/screenshots/lazarus/_1437_PresenceClient_screen.jpg)

**`_1438_WatchServer` — C4 water-mark watchdog (server): watches thresholds and records triggers**

![lazarus _1438_WatchServer](demos/screenshots/lazarus/_1438_WatchServer_screen.jpg)

**`_1439_WatchClient` — C4 water-mark watchdog (client): connects to 1438 and views levels and triggers**

![lazarus _1439_WatchClient](demos/screenshots/lazarus/_1439_WatchClient_screen.jpg)

**`_1440_AuditServer` — C4 audit station (server): receives inspection results and builds reports**

![lazarus _1440_AuditServer](demos/screenshots/lazarus/_1440_AuditServer_screen.jpg)

**`_1441_AuditClient` — C4 audit station (client): submits inspection items and views reports**

![lazarus _1441_AuditClient](demos/screenshots/lazarus/_1441_AuditClient_screen.jpg)

**`_1442_RandServer` — C4 number issuer (server): hands out incrementing numbers**

![lazarus _1442_RandServer](demos/screenshots/lazarus/_1442_RandServer_screen.jpg)

**`_1443_RandClient` — C4 number issuer (client): takes numbers from 1442 and verifies them**

![lazarus _1443_RandClient](demos/screenshots/lazarus/_1443_RandClient_screen.jpg)

**`_1444_ConfServer` — C4 configuration centre (server): stores and distributes configuration**

![lazarus _1444_ConfServer](demos/screenshots/lazarus/_1444_ConfServer_screen.jpg)

**`_1445_ConfClient` — C4 configuration centre (client): reads and updates configuration**

![lazarus _1445_ConfClient](demos/screenshots/lazarus/_1445_ConfClient_screen.jpg)

**`_1446_AliasServer` — C4 name book (server): maintains name-to-address mappings**

![lazarus _1446_AliasServer](demos/screenshots/lazarus/_1446_AliasServer_screen.jpg)

**`_1447_AliasClient` — C4 name book (client): registers and resolves names**

![lazarus _1447_AliasClient](demos/screenshots/lazarus/_1447_AliasClient_screen.jpg)

**`_1448_KVServer` — C4 small data store (server): provides key-value access**

![lazarus _1448_KVServer](demos/screenshots/lazarus/_1448_KVServer_screen.jpg)

**`_1449_KVClient` — C4 small data store (client): reads and writes keys and shows results**

![lazarus _1449_KVClient](demos/screenshots/lazarus/_1449_KVClient_screen.jpg)

**`_1450_LogServer` — C4 log pool (server): collects client logs**

![lazarus _1450_LogServer](demos/screenshots/lazarus/_1450_LogServer_screen.jpg)

**`_1451_LogClient` — C4 log pool (client): writes logs to 1450**

![lazarus _1451_LogClient](demos/screenshots/lazarus/_1451_LogClient_screen.jpg)

**`_1452_AccServer` — C4 account desk (server): registers and verifies accounts**

![lazarus _1452_AccServer](demos/screenshots/lazarus/_1452_AccServer_screen.jpg)

**`_1453_AccClient` — C4 account desk (client): registers, logs in and shows account state**

![lazarus _1453_AccClient](demos/screenshots/lazarus/_1453_AccClient_screen.jpg)

**`_1454_DirServer` — C4 service directory (server): publishes and queries the service directory**

![lazarus _1454_DirServer](demos/screenshots/lazarus/_1454_DirServer_screen.jpg)

**`_1455_DirClient` — C4 service directory (client): browses the service directory**

![lazarus _1455_DirClient](demos/screenshots/lazarus/_1455_DirClient_screen.jpg)

**`_1456_ChestServer` — C4 file chest (server): stores and serves files**

![lazarus _1456_ChestServer](demos/screenshots/lazarus/_1456_ChestServer_screen.jpg)

**`_1457_ChestClient` — C4 file chest (client): uploads, downloads and browses files**

![lazarus _1457_ChestClient](demos/screenshots/lazarus/_1457_ChestClient_screen.jpg)

**`_1458_GateServer` — C4 gate (server): checks credentials and grants access**

![lazarus _1458_GateServer](demos/screenshots/lazarus/_1458_GateServer_screen.jpg)

**`_1459_GateClient` — C4 gate (client): requests access and shows the authentication result**

![lazarus _1459_GateClient](demos/screenshots/lazarus/_1459_GateClient_screen.jpg)

**`_1460_SweepServer` — C4 chest sweep (server): cleans file chests by policy**

![lazarus _1460_SweepServer](demos/screenshots/lazarus/_1460_SweepServer_screen.jpg)

**`_1461_SweepClient` — C4 chest sweep (client): triggers cleanup and shows statistics**

![lazarus _1461_SweepClient](demos/screenshots/lazarus/_1461_SweepClient_screen.jpg)

**`_1462_SweepStaffServer` — C4 staff sweep (server): removes expired staff records**

![lazarus _1462_SweepStaffServer](demos/screenshots/lazarus/_1462_SweepStaffServer_screen.jpg)

**`_1463_SweepStaffClient` — C4 staff sweep (client): triggers staff cleanup and shows results**

![lazarus _1463_SweepStaffClient](demos/screenshots/lazarus/_1463_SweepStaffClient_screen.jpg)

**`_1464_TransitServer` — C4 transit station (server): relays and buffers data between peers**

![lazarus _1464_TransitServer](demos/screenshots/lazarus/_1464_TransitServer_screen.jpg)

**`_1465_TransitClient` — C4 transit station (client): sends and receives through 1464**

![lazarus _1465_TransitClient](demos/screenshots/lazarus/_1465_TransitClient_screen.jpg)

**`_1466_FastCopyServer` — C4 fast-copy share (server): shared file source supporting fast copy**

![lazarus _1466_FastCopyServer](demos/screenshots/lazarus/_1466_FastCopyServer_screen.jpg)

**`_1467_FastCopyClient` — C4 fast-copy share (client): copies files quickly from the shared source**

![lazarus _1467_FastCopyClient](demos/screenshots/lazarus/_1467_FastCopyClient_screen.jpg)

**`_1474_BigBoxServer` — C4 big-box drop (server): receives large item fragments and stores them**

![lazarus _1474_BigBoxServer](demos/screenshots/lazarus/_1474_BigBoxServer_screen.jpg)

**`_1475_BigBoxClient` — C4 big-box drop (client): uploads large items and shows fragment progress**

![lazarus _1475_BigBoxClient](demos/screenshots/lazarus/_1475_BigBoxClient_screen.jpg)

**`_1476_LogHubServer` — C4 log hub (server): aggregates logs from multiple sources**

![lazarus _1476_LogHubServer](demos/screenshots/lazarus/_1476_LogHubServer_screen.jpg)

**`_1477_LogHubClient` — C4 log hub (viewer): connects to 1476 and views aggregated logs**

![lazarus _1477_LogHubClient](demos/screenshots/lazarus/_1477_LogHubClient_screen.jpg)

**`_1478_ConfigHubServer` — C4 config hub (server): distributes configuration centrally**

![lazarus _1478_ConfigHubServer](demos/screenshots/lazarus/_1478_ConfigHubServer_screen.jpg)

**`_1479_ConfigHubClient` — C4 config hub (console): edits and publishes configuration**

![lazarus _1479_ConfigHubClient](demos/screenshots/lazarus/_1479_ConfigHubClient_screen.jpg)

**`_1480_JobQueueServer` — C4 job queue (server): queues and schedules jobs**

![lazarus _1480_JobQueueServer](demos/screenshots/lazarus/_1480_JobQueueServer_screen.jpg)

**`_1481_JobQueueClient` — C4 job queue (console): submits and views jobs**

![lazarus _1481_JobQueueClient](demos/screenshots/lazarus/_1481_JobQueueClient_screen.jpg)

**`_1482_QuotaServer` — C4 quota limiter (server): admits or rejects traffic by quota**

![lazarus _1482_QuotaServer](demos/screenshots/lazarus/_1482_QuotaServer_screen.jpg)

**`_1483_QuotaClient` — C4 quota limiter (console): exercises quotas and shows the outcome**

![lazarus _1483_QuotaClient](demos/screenshots/lazarus/_1483_QuotaClient_screen.jpg)

**`_1484_ImageStation` — C4 image station (server): distributes image files**

![lazarus _1484_ImageStation](demos/screenshots/lazarus/_1484_ImageStation_screen.jpg)

**`_1485_ImageClient` — C4 image station (downloader): downloads images from 1484**

![lazarus _1485_ImageClient](demos/screenshots/lazarus/_1485_ImageClient_screen.jpg)

**`_1486_LeaseLockServer` — C4 lease lock (server): issues and renews leases**

![lazarus _1486_LeaseLockServer](demos/screenshots/lazarus/_1486_LeaseLockServer_screen.jpg)

**`_1487_LeaseLockClient` — C4 lease lock (client): acquires, renews and releases leases**

![lazarus _1487_LeaseLockClient](demos/screenshots/lazarus/_1487_LeaseLockClient_screen.jpg)

**`_1488_DigestServer` — C4 parallel digest (server): accepts digest jobs and returns results**

![lazarus _1488_DigestServer](demos/screenshots/lazarus/_1488_DigestServer_screen.jpg)

**`_1488_ParallelDigest` — Digest core check bench: verifies the seven invariants of the parallel digest**

![lazarus _1488_ParallelDigest](demos/screenshots/lazarus/_1488_ParallelDigest_screen.jpg)

**`_1489_DigestClient` — C4 parallel digest (client): submits digest jobs and verifies results**

![lazarus _1489_DigestClient](demos/screenshots/lazarus/_1489_DigestClient_screen.jpg)

**`_1490_SyncCore` — Incremental patch bench: plans, applies and re-verifies incremental patches**

![lazarus _1490_SyncCore](demos/screenshots/lazarus/_1490_SyncCore_screen.jpg)

**`_1490_SyncServer` — C4 incremental sync (source side): serves incremental changes**

![lazarus _1490_SyncServer](demos/screenshots/lazarus/_1490_SyncServer_screen.jpg)

**`_1491_SyncClient` — C4 incremental sync (target side): pulls and applies incremental changes**

![lazarus _1491_SyncClient](demos/screenshots/lazarus/_1491_SyncClient_screen.jpg)

**`_1492_DualMain` — Dual main threads: runs a whole ZNet stack on a second main thread in one process**

![lazarus _1492_DualMain](demos/screenshots/lazarus/_1492_DualMain_screen.jpg)

**`_1493_CrossSocketLab` — Transport lab: connection load server and loopback probe combined in one window**

![lazarus _1493_CrossSocketLab](demos/screenshots/lazarus/_1493_CrossSocketLab_screen.jpg)

**`_1494_LinkTest` — Link test: smallest launchable project verifying ZNet linkage and form startup**

![lazarus _1494_LinkTest](demos/screenshots/lazarus/_1494_LinkTest_screen.jpg)

**`_1495_C4Templet` — C4 application template generator: picks registered classes and emits paste-ready template code**

![lazarus _1495_C4Templet](demos/screenshots/lazarus/_1495_C4Templet_screen.jpg)

**`_1496_NetProbe` — In-process loopback probe: verifies bidirectional stream commands after the handshake**

![lazarus _1496_NetProbe](demos/screenshots/lazarus/_1496_NetProbe_screen.jpg)

**`_1497_FS3VaultServer` — C4 FS3 vault (server): FS3 network-drive storage service**

![lazarus _1497_FS3VaultServer](demos/screenshots/lazarus/_1497_FS3VaultServer_screen.jpg)

**`_1498_FS3VaultClient` — C4 FS3 vault (client): stores and retrieves files through 1497**

![lazarus _1498_FS3VaultClient](demos/screenshots/lazarus/_1498_FS3VaultClient_screen.jpg)

### Lazarus · CrossScoket_Demo (16)

**`_1150_CrossSocketDemo` — CrossSocket scale lab: connection scaling demonstration**

![lazarus _1150_CrossSocketDemo](demos/screenshots/lazarus/_1150_CrossSocketDemo_screen.jpg)

**`_1151_CrossSocketEchoServer` — CrossSocket echo server: standalone process that receives and echoes data**

![lazarus _1151_CrossSocketEchoServer](demos/screenshots/lazarus/_1151_CrossSocketEchoServer_screen.jpg)

**`_1152_CrossSocketLoadClient` — CrossSocket load client: drives connection and traffic load against the echo server**

![lazarus _1152_CrossSocketLoadClient](demos/screenshots/lazarus/_1152_CrossSocketLoadClient_screen.jpg)

**`_1153_CrossSocketPayload` — Payload throughput bench: self-driven payload throughput in one process**

![lazarus _1153_CrossSocketPayload](demos/screenshots/lazarus/_1153_CrossSocketPayload_screen.jpg)

**`_1154_CrossSocketReconnect` — Reconnect bench: server, client and forced drops in one process**

![lazarus _1154_CrossSocketReconnect](demos/screenshots/lazarus/_1154_CrossSocketReconnect_screen.jpg)

**`_1155_CrossSocketLadder` — Ladder bench: raises the target step by step and observes the server**

![lazarus _1155_CrossSocketLadder](demos/screenshots/lazarus/_1155_CrossSocketLadder_screen.jpg)

**`_1156_CrossSocketTeardown` — Teardown speed bench: ramp up, hold, one CloseAll and timing**

![lazarus _1156_CrossSocketTeardown](demos/screenshots/lazarus/_1156_CrossSocketTeardown_screen.jpg)

**`_1156_MobileProbe` — Mobile target probe: windowed probe**

![lazarus _1156_MobileProbe](demos/screenshots/lazarus/_1156_MobileProbe_screen.jpg)

**`_1157_CrossSocketHandleLeak` — Handle and memory leak regression: build up, drop, repeat and check**

![lazarus _1157_CrossSocketHandleLeak](demos/screenshots/lazarus/_1157_CrossSocketHandleLeak_screen.jpg)

**`_1158_CrossPlatformLeakBoard` — Cross-platform leak board: compares connection and handle reclamation across platforms**

![lazarus _1158_CrossPlatformLeakBoard](demos/screenshots/lazarus/_1158_CrossPlatformLeakBoard_screen.jpg)

**`_1159_CrossSocketIdleClose` — Idle close bench: measures CloseAll to Shutdown latency**

![lazarus _1159_CrossSocketIdleClose](demos/screenshots/lazarus/_1159_CrossSocketIdleClose_screen.jpg)

**`_1160_CloseIdempotency` — Close idempotency: closes the same idle batch twice**

![lazarus _1160_CloseIdempotency](demos/screenshots/lazarus/_1160_CloseIdempotency_screen.jpg)

**`_1161_PortRefill` — Port readback: Listen(host, 0), read the system-assigned port and rebind**

![lazarus _1161_PortRefill](demos/screenshots/lazarus/_1161_PortRefill_screen.jpg)

**`_1162_EngineLifecycle` — Engine lifecycle: verifies whether Engine := nil really destroys the engine**

![lazarus _1162_EngineLifecycle](demos/screenshots/lazarus/_1162_EngineLifecycle_screen.jpg)

**`_1163_CrossSocketRebuild` — Rebuild cost: time to bring everything down and up again**

![lazarus _1163_CrossSocketRebuild](demos/screenshots/lazarus/_1163_CrossSocketRebuild_screen.jpg)

**`_1164_CrossSocketIntegrity` — Integrity check: sends a fixed pattern, echoes it back and compares every byte**

![lazarus _1164_CrossSocketIntegrity](demos/screenshots/lazarus/_1164_CrossSocketIntegrity_screen.jpg)

---

## About the author

**Lao Zhang (QQ: 600585)** — independent developer (PassByYou888), maintaining the Z-family open-source projects. Projects and feedback: <https://github.com/PassByYou888>.
