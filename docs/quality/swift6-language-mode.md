---
id: STANDARD-SWIFT6-LANGUAGE-MODE
title: Swift 6 语言模式迁移记录
type: standard
status: active
version: 1.0
created: 2027-01-02
updated: 2027-01-02
scope: ImageGallery、Safari 扩展、NativeHost、ImageGalleryTests 与 ImageGalleryUITests 的 Swift 语言模式
---

# Swift 6 语言模式迁移记录

2027-01-02 把全部 Swift 目标从 Swift 5.9 语言模式切到 **Swift 6 语言模式**，未改动任何 Swift 源码；迁移前后本地干净构建与 CI 双语言单测均通过。

## 迁移前状态

项目在语言模式切换前已具备 Swift 6 语义所需的编译设置，这是本次零源码改动通过的原因：

| 设置 | 迁移前 | 迁移后 |
|---|---|---|
| `SWIFT_VERSION`（5 个目标 × Debug/Release 共 10 个配置） | `5.9` | `6.0` |
| `SWIFT_STRICT_CONCURRENCY` | app / 扩展 / Tests / UITests 为 `complete`；NativeHost 为 `minimal` | 10 个配置全部 `complete` |
| `SWIFT_DEFAULT_ACTOR_ISOLATION` | app / 扩展 / Tests / UITests 为 `MainActor`；NativeHost 未设置 | 不变 |
| `SWIFT_APPROACHABLE_CONCURRENCY` | app / 扩展 / Tests / UITests 为 `YES`；NativeHost 未设置 | 不变 |

## 评估方法

在 Xcode 27.3（Build 27C47）、macOS 27.3.1 上，用命令行覆盖 `SWIFT_VERSION=6.0 SWIFT_STRICT_CONCURRENCY=complete` 对未修改的工作树做干净编译（每次全新 `-derivedDataPath`），以编译器诊断为准：

| 试编译 | 结果 | 诊断 |
|---|---|---|
| Debug `build`（app + Safari 扩展 + NativeHost） | `** BUILD SUCCEEDED **` | 0 error / 0 Swift warning（仅 2 条 AppIntents 元数据提取提示） |
| Debug `build-for-testing`（另含 Tests 173 文件、UITests 58 文件） | `** TEST BUILD SUCCEEDED **` | 0 error / 0 Swift warning |
| Release `build` | `** BUILD SUCCEEDED **` | 0 error / 0 Swift warning |

编译器日志中全部编译调用携带 `-swift-version 6`，覆盖 `ImageGallery`、`ImageGalleryNativeHost`、`ImageGallerySafariExtension`、`ImageGalleryTests`、`ImageGalleryUITests` 五个目标。

`scripts/scans/swift6-mode-scan.py` 同期报告 124 项（含 16 项 HIGH，例如把 `@unchecked Sendable`、`Task { self... }` 判为 Swift 6 模式错误），与真实编译器结果不符：这些启发式规则不识别锁保护的 `@unchecked Sendable` 与 actor 隔离语义。该扫描器未接入 `scripts/run-static-analysis.py` 的门禁，只作历史参考，迁移依据以编译器为准。

## 落地改动

- `ImageGallery.xcodeproj/project.pbxproj`：10 个目标配置 `SWIFT_VERSION = 6.0`；`ImageGalleryNativeHost` 的 `SWIFT_STRICT_CONCURRENCY` 由 `minimal` 对齐为 `complete`。
- `scripts/tests/test_docs_contracts.py`：新增 `test_every_swift_target_uses_language_mode_6`，断言 10 个配置均为 `6.0`、无 `5.x` 残留、严格并发均为 `complete`、无 `minimal`。
- 未修改任何 Swift 源码。

## 风险与后续

- 本地工具链为 Xcode 27.3，CI 为 Xcode 26.6；两者对并发诊断的严格程度曾出现差异，因此以 `test` workflow 在双测试计划配置上的结果为准。
- 未来新增目标或配置时，契约测试会拦截 `5.x` 或 `minimal` 的回归。
- 迁移后的诊断要求：本地干净构建与 CI 保持 0 Swift 诊断；如出现新诊断，按缺陷修复，不通过关闭严格并发来消除。

## 验证记录

- 本地：`unittest` 190 项通过；`run-static-analysis.py` PASS；布局、复杂度、文档头、文档链接、bug-scan、`release-gate.rb`、`git diff --check` 通过；改后工程配置的干净 `build-for-testing` 输出 `-swift-version 6` 且 0 Swift 诊断。
- CI：见 [运行时验证记录](runtime-verification-log.md) 的 Swift 6 迁移行。
