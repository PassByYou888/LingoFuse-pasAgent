# zNetV2 许可协议统一说明

> 适用项目：`zNetV2`（GitHub：`PassByYou888/zNetV2`）
> 规范版本：Z 系 GitHub 开源项目《许可协议统一规范》v1.0（2026-12-21）
> 整理基线：`main` 分支提交 `7686efd`（整理前 HEAD）；本文件只汇总许可事实，不替代根 `LICENSE` 与第三方许可原文，也不构成法律意见。

## 1. 结论速览

- 项目定位：Object Pascal 网络与分布式应用内核库（CrossSocket-FPC 唯一网络接口 + C4 集群 + ZDB2/FS3）
- 根许可：**MIT**
- SPDX 标识：`MIT`
- 版权归属：Copyright (c) 2026 老张（PassByYou888）；第三方组件与原生 DLL 版权归各权利人
- 根许可全文：`LICENSE`（MIT）
- 第三方材料登记：无独立 `THIRD_PARTY_NOTICES.md` 或 `LICENSES/`；第三方在 README 许可段列明
- 许可结构：MIT 主许可 + `source/` 第三方组件原许可 + `binary/` 第三方原生 DLL 各自许可
- 商业分发关注度：**中**。MIT 主许可但缺少第三方清单与全文；含 tcmalloc 来源待核实、AES/Int128 历史来源与 Serpent 未决。

## 2. 原创部分与许可范围

网络运行时源码、文档、演示与整理工作由老张编写，按根目录 MIT 发布；CrossSocket-FPC 是作者借鉴旧版 Delphi CrossSocket 设计思路后独立重写的实现，已获原作者同意，按老张 MIT 发布，不继承参考仓库 LGPL-3.0。

## 3. 第三方组件与派生来源

- `source/Z.Delphi.JsonDataObjects.pas`：JsonDataObjects（MIT，Andreas Hausladen）；部分文件头在整理时被统一为 LaoZhang MIT，不改变原归属。
- `source/Z.MD5.pas` 与汇编（Peter Sawatzki / Maxim Masiutin，MPL-2.0 或 LGPL-3.0-or-later 双许可）；Blowfish（mbed TLS 移植，Apache-2.0，ARM Limited）。
- Serpent（官方参考实现移植，上游未附明确许可文本，列为残余风险）；`Z.AES.pas`（历史来源注释：EldoS / Alexander Ionov）与 `Z.Int128.pas`（历史来源注释：eStreamSoftware/delphi-int128）。
- `binary/` 第三方原生 DLL：jemalloc（BSD-2-Clause）、mimalloc（MIT，Microsoft）、Snappy（BSD-3-Clause）、tcmalloc（来源待核实：Google tcmalloc 为 Apache-2.0，gperftools 为 BSD-3-Clause）。

## 4. 非代码资产、预编译产物与外部依赖

- `binary/dll/` 随附第三方原生 DLL（jemalloc、mimalloc、Snappy、tcmalloc 等）；`binary/` 另有说明文档。
- 219 张演示截图；`demos/` 的 Delphi 与 Lazarus 工程与截图；`source-data/` 迁移配置。
- `source/include_path.txt` 是母体保留的 Delphi 搜索路径清单（含历史绝对路径），仅作参考。

## 5. 专利、标准与名称

- 网络协议、压缩与加密算法可能涉及独立专利；MIT 只授予著作权许可，不提供专利许可。
- CrossSocket 名称仅用于说明来源与兼容性，不暗示原作者为衍生作品背书。

## 6. 分发义务与使用前自评

- 分发源码或二进制前：保留 `LICENSE`、版权声明与源文件头归属；本仓库目前没有独立 `THIRD_PARTY_NOTICES.md` 或 `LICENSES/`，正式分发前须按第 7 节补齐第三方声明与全文。如项目为 GPL 许可，须按 GPLv3 提供对应源码并沿用同一许可。
- 修改第三方文件时：保留原版权头与许可声明，并注明修改内容与日期。
- 商业分发、闭源集成、应用商店或硬件内置前：逐项核对第 3、4、5 节的第三方条款与专利状态；GPL 项目不得把衍生作品改为闭源专有许可。
- 不接受任一残余风险时：先替换相关组件或取得授权，否则不要使用或分发。

## 7. 残余风险与待办

- `binary/` 中 tcmalloc DLL 来源待核实；jemalloc、mimalloc、Snappy 的许可全文未随仓集中提供。
- `source/` 第三方组件未附 `THIRD_PARTY_NOTICES.md` 与 `LICENSES/`；商业分发前需按 README 补全归属与许可文本。
- `Z.AES.pas` / `Z.Int128.pas` 历史来源未清理；Serpent 上游许可未附。
- 10 万连接是接口/架构层理论负载数字，不是单机实际容量承诺；实际上限受 CPU、内存、存储与负载限制。

## 8. 维护规则

- 根 `LICENSE` 是根许可的唯一权威文本；本文件只做汇总，冲突时以根许可与第三方原文为准。
- 新增或升级第三方代码、资源、预编译产物时，同步更新 `THIRD_PARTY_NOTICES.md`、`LICENSES/`、源文件头与本文件。
- 第三方许可不得被根许可覆盖或重写；不得删除上游版权头与许可文本。
- 修改本文件须更新整理日期与基线提交。

## 9. 声明

本文件不构成法律意见，不提供专利 FTO 分析，也不构成权利无瑕疵担保。采用前请按自身使用场景核对全部许可原文；有商业或合规疑问时咨询专业律师。
