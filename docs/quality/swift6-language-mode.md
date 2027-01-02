---
id: STANDARD-SWIFT6-LANGUAGE-MODE
title: Swift 6 语言模式迁移记录
type: standard
status: active
version: 1.1
created: 2027-01-02
updated: 2027-01-02
scope: ImageGallery、Safari 扩展、NativeHost、ImageGalleryTests 与 ImageGalleryUITests 的 Swift 语言模式
---

# Swift 6 语言模式迁移记录

2027-01-02 把全部 Swift 目标从 Swift 5.9 语言模式切到 **Swift 6 语言模式**，并在 CI 的 Xcode 26.6 工具链上验证通过。迁移改了 10 个目标配置与 2 个文件的 3 处闭包写法（等价改写），拆分了 1 个受限函数；无行为变化。

## 配置变化

| 设置 | 迁移前 | 迁移后 |
|---|---|---|
| `SWIFT_VERSION`（5 个目标 × Debug/Release 共 10 个配置） | `5.9` | `6.0` |
| `SWIFT_STRICT_CONCURRENCY` | app / 扩展 / Tests / UITests 为 `complete`；NativeHost 为 `minimal` | 10 个配置全部 `complete` |
| `SWIFT_DEFAULT_ACTOR_ISOLATION` | app / 扩展 / Tests / UITests 为 `MainActor`；NativeHost 未设置 | 不变 |
| `SWIFT_APPROACHABLE_CONCURRENCY` | app / 扩展 / Tests / UITests 为 `YES`；NativeHost 未设置 | 不变 |

项目原先已开启 complete 严格并发、默认 `MainActor` 隔离与 approachable concurrency，因此本地试编译阶段无需改动代码即通过。

## 本地试编译（Xcode 27.3）

在 Xcode 27.3（27C47）/ macOS 27.3.1 上，用命令行覆盖 `SWIFT_VERSION=6.0 SWIFT_STRICT_CONCURRENCY=complete` 对未修改的工作树做干净编译（每次全新 `-derivedDataPath`）：

| 试编译 | 结果 | 诊断 |
|---|---|---|
| Debug `build`（app + Safari 扩展 + NativeHost） | `** BUILD SUCCEEDED **` | 0 error / 0 Swift warning（仅 2 条 AppIntents 元数据提示） |
| Debug `build-for-testing`（含 Tests 173 文件、UITests 58 文件） | `** TEST BUILD SUCCEEDED **` | 0 error / 0 Swift warning |
| Release `build` | `** BUILD SUCCEEDED **` | 0 error / 0 Swift warning |

`scripts/scans/swift6-mode-scan.py` 同期报告的 124 项（含 16 项 HIGH，如把 `@unchecked Sendable`、`Task { self... }` 判为 Swift 6 模式错误）与编译器结果不符，是启发式误报；该扫描器未接入 `scripts/run-static-analysis.py` 的门禁，不作为迁移依据。

## CI 工具链暴露的编译器缺陷与绕过

把配置切到 6.0 后（`52b260e7`），CI 的 `macos-26-intel` / Xcode 26.6 在 **x86_64** 上编译 app 目标时 `swift-frontend` 崩溃（IRGen `report_size_overflow` in `SyncCallEmission::setArgs`），本地 Xcode 27.3（arm64 与 x86_64 目标）均不复现。崩溃在生成 `@isolated(any) @Sendable (T, Actor?) -> ()` → `(T) -> ()` 的 reabstraction thunk 时发生，触发点是 SwiftUI `Binding(get:set:)` 的 setter 实参不是闭包字面量，而是方法引用或闭包值（转成 `@isolated(any) @Sendable` 时生成 actor 参数 thunk）：

| 崩溃位置 | 原写法 | 等价改写 |
|---|---|---|
| `MediaPlaybackControls.swift`（Float） | `Binding(get:set: session.setPlaybackRate)`；同文件 `Button(action: session.togglePlayback)` | `set: { session.setPlaybackRate($0) }`；`Button { session.togglePlayback() } label:` |
| `BatchPhotoInfoInspectorView.swift`（Date） | `Binding(get:set: onSetCaptureDate)` | `set: { onSetCaptureDate($0) }` |

两处改写分别落在 `6478221f`、`eb5b4b7c`，都是 SwiftUI 常见写法，语义不变；按增量格式门禁对这两个文件做了 `swift-format`。格式化使 `BatchPhotoInfoInspectorView.membershipMenu` 从 37 行变为 38 行，触发复杂度预算「只减不增」门禁，于是拆出 `membershipMenuControl` 与 `membershipMenuButton`（嵌套深度 6→≤4），并在 `cfcd1431` 把该条目从 `scripts/complexity-budgets.json` 移除（84→83）。

该编译器缺陷属 Xcode 26.6 的 IRGen 问题：在工具链升级前，新增「把 `@MainActor` 闭包值/方法引用直接传给 `@isolated(any)` 参数」的写法仍可能在 CI 触发同类崩溃；CI 的 `Build and Test` 会拦住，届时按同一方式在调用点包一层闭包字面量即可。

## 落地改动

- `ImageGallery.xcodeproj/project.pbxproj`：10 个目标配置 `SWIFT_VERSION = 6.0`；`ImageGalleryNativeHost` 的 `SWIFT_STRICT_CONCURRENCY` 由 `minimal` 对齐为 `complete`（`52b260e7`）。
- `scripts/tests/test_docs_contracts.py`：新增 `test_every_swift_target_uses_language_mode_6`，断言 10 个配置均为 `6.0`、无 `5.x`、严格并发均为 `complete`、无 `minimal`。
- `MediaPlaybackControls.swift`、`BatchPhotoInfoInspectorView.swift` 的 3 处闭包写法与菜单拆分见上节。
- `scripts/complexity-budgets.json`：移除 `BatchPhotoInfoInspectorView.swift::membershipMenu`（83 个候选）。

## 验证记录

本地：`unittest` 190 项、`run-static-analysis.py` PASS、复杂度 83、布局、文档头 32 份、链接全解析、`bug-scan` 0 HIGH、`release-gate.rb` 11/11；改后工程配置的干净 Debug `build-for-testing` 全部 `-swift-version 6` 且 0 Swift 诊断。

CI（`macos-26-intel` / Xcode 26.6，[test workflow](../../.github/workflows/test.yml)）：

| 提交 | run | 结果 |
|---|---|---|
| `52b260e7` | [53297676395](https://github.com/Serendipity-026/ImageGallery/actions/runs/53297676395) | `Build and Test` 失败：`MediaPlaybackControls.swift` IRGen 崩溃 |
| `6478221f` | [53298420075](https://github.com/Serendipity-026/ImageGallery/actions/runs/53298420075) | `Build and Test` 失败：崩溃移至 `BatchPhotoInfoInspectorView.swift` |
| `eb5b4b7c` | [53299057762](https://github.com/Serendipity-026/ImageGallery/actions/runs/53299057762) | `Build and Test` **success**（Swift 6 编译 + 双配置 `ImageGalleryTests`）；`Static Analysis` 失败：`membershipMenu` 复杂度行数 +1 |
| `cfcd1431` | [53299886949](https://github.com/Serendipity-026/ImageGallery/actions/runs/53299886949) | **全绿**（`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` skipped） |

中间实验在分支 `codex/swift6-workaround` 上完成，快进到 `master` 后已删除。
