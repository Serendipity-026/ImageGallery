# CI 单元测试宿主崩溃：SwiftData Spotlight 索引竞争（2026-12-01）

## 结论

CI 上连续两次 Unit Tests 失败，不是断言失败，而是 XCTest 宿主进程在
SwiftData 打开带 `@Attribute(.spotlight)` 的模型时崩溃。根因是 Core Data 的
Spotlight 重新索引（`NSCoreDataCoreSpotlightDelegate`）在临时
`ModelContainer` 释放后仍使用其 coordinator，抛出 Objective-C 异常并
`_Unwind_RaiseException`，最终以 `EXC_BAD_ACCESS / SIGSEGV` 结束进程。

修复：删除三个 `.spotlight` 属性，改用 SwiftData `#Index` 宏保留真实
SQLite 索引；项目从未使用 CoreSpotlight 搜索结果，因此没有功能损失。

## 症状

| run | head | 结果 | 被归因的测试（无断言消息） |
| --- | --- | --- | --- |
| 46549388444 | b7e2410d | Unit Tests 失败 | `MarkupPersistenceTests.failedSaveRestoresPreviousMarkup()` |
| 46552436997 | b4a40afa | Unit Tests 失败 | `MediaImportTests.importsMarkdownIntoManagedLibrary()` |

两次日志都有 `Restarting after unexpected exit, crash, or test timeout`，
重启后剩余测试全部通过（626/77、613/75 suites）。崩溃点归因是随机的，
说明缺陷在测试宿主而非某个具体测试。

## 取证

- 下载 run 46552436997 的 xcresult artifact（id 15443425496）：
  `xcrun xcresulttool get test-results test-details --path /tmp/ci-run.xcresult \
    --test-id 'MediaImportTests/importsMarkdownIntoManagedLibrary()' --format json`
  显示子节点 `Crash: ImageGallery at <external symbol>` 与附件
  `Crash Log 2026-12-01 at 09.30.16 上午.ips`。
- 崩溃线程 2 的队列名：`NSManagedObjectContext 0x600002bc4420: Spotlight_reindex`。
- 栈：`_Unwind_RaiseException → __cxa_rethrow → objc_exception_rethrow →
  developerSubmittedBlockToNSManagedObjectContextPerform → performBlockAndWait →
  __50-[NSCoreDataCoreSpotlightDelegate _doFullReimport]_block_invoke →
  -[NSCoreDataCoreSpotlightDelegate _doFullReimport] →
  __61-[NSCoreDataCoreSpotlightDelegate _initializePersistentStore]_block_invoke_2`。
- 同一时间窗口（01:30:08–09，Suite `NP-901 library backup`，该套件临时建库/删库）：
  - `CoreData: error: Illegal attempt to save to a file that was never opened.
    "This NSPersistentStoreCoordinator has no persistent stores (unknown)."`
  - `Exception when trying to save store metadata reset to Spotlight import tracking`
    （NSCocoaErrorDomain Code=134060）
  - `NSInvalidArgumentException ... persistent store is not reachable from this
    NSManagedObjectContext's coordinator ... while attempting to update Spotlight client state`
- 项目早已为同类问题在生产代码里加过规避：
  `ImageGallery/Services/LibraryRestoreValidationProcess.swift`（进程末尾 `_exit(0)`）、
  `ImageGallery/Services/LibraryRestoreStoreValidator.swift`（`retainUntilProcessExit`）。

## 修复

| 文件 | 变更 |
| --- | --- |
| `ImageGallery/Domain/Models/Photo.swift` | `.spotlight` filename/importedAt → 普通 `var`，顶部加 `#Index<Photo>([\.filename], [\.importedAt])` |
| `ImageGallery/Domain/Models/PhotoMetadata.swift` | `.spotlight` capturedAt → 普通 `var`，顶部加 `#Index<PhotoMetadata>([\.capturedAt])` |
| `ImageGalleryTests/Domain/PhotoAlbumMembershipTests.swift` | 去掉两处等待 Spotlight 索引结束的 `Task.sleep(for: .seconds(1))` |
| `ImageGallery/Services/LibraryRestoreValidationProcess.swift` 等 | 注释改为通用表述，不再指向 Spotlight |
| `scripts/tests/test_static_scan_contracts.py` | 新增契约：Domain 模型禁止 `@Attribute(.spotlight)`，并要求两个 `#Index` 声明存在 |

## 兼容性验证（探针）

用独立 Swift 脚本验证索引元数据不进 entity checksum：

1. `make_a2.swift`：用带 `.spotlight` 的模型创建 `Schema.Version(8,0,0)` 的 store。
2. `open_b2.swift`：去掉 `.spotlight` 的同一版本模型可以打开该 store。
3. `open_b3.swift`：删除 `.spotlight` 并添加 `#Index` 的同一版本模型可以打开，
   输出 `B3 opened store with #Index, items=1`。

因此不需要提升 schema 版本，也不改
`ImageGalleryLibraryFormat` / `ImageGalleryMigrationPlan` / schema 契约测试。

## 验证方式

- 本地 `xcodebuild ... build-for-testing` + `test-without-building -only-testing:ImageGalleryTests`（需伪终端）。
- `python3 scripts/run-static-analysis.py`、`ruby scripts/release-gate.rb`、
  `python3 -m unittest discover -s scripts/tests -p 'test_*.py'`、`scripts/check-docs-links.py`。
- 最终以远端 CI run 全绿（含 Unit Tests 不再出现 Restarting）为准。
