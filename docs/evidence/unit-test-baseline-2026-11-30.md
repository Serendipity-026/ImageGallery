# 单元测试基线：恢复/删除服务补测与实际执行方式修正

日期：2026-11-30 · 状态：新增 9 个测试文件、44 个测试实跑通过 · 未推送远端

## 背景

B 类补测：以下 9 个服务/组件此前没有任何测试引用（约 795 行生产代码，均为 clean 文件）：

- `LibraryRestoreTransaction`（142 行）
- `LibraryRestorePathRelocator`（98 行）
- `LibraryRestoreValidationProcess`（54 行）
- `LibraryInstanceLock`（83 行）
- `PhotoRemovalTombstones`（34 行）
- `PhotoRelinkingService`（157 行）
- `OriginalEditRetention`（204 行）
- `PhotoFileReferenceIndex`（23 行）
- `LibraryMutationPublication`（330 行，当时为在途改造的 M 文件，测试锁定其现有 API）

## 新增测试（9 文件 / 44 个测试）

| 测试文件 | 测试数 | 覆盖点 |
|---|---|---|
| `ImageGalleryTests/LibraryRestoreTransactionTests.swift` | 8 | journal 路径、重复 begin 拒绝、permitsValidation 仅限自己的 prepared staging、commit 清理、缺 journal/缺根、recover 回滚与隔离、首装保留 journal、手工 committed、坏 journal fail-closed |
| `ImageGalleryTests/LibraryRestorePathRelocatorTests.swift` | 8 | production 布局、根不匹配拒绝、嵌套歧义拒绝、首路径 pin、stagedURL 映射、prepareLayout 生产布局迁移、已匹配保留、缺失/歧义/未知 store 拒绝 |
| `ImageGalleryTests/LibraryRestoreValidationProcessTests.swift` | 3 | 缺 executable、staging 不被 journal 拥有、真实预检进程退出码 |
| `ImageGalleryTests/LibraryInstanceLockTests.swift` | 4 | 根/非 file URL 拒绝、marker 位置、同进程二次 acquire 为 inUse、symlink root 共享物理锁 |
| `ImageGalleryTests/PhotoRemovalTombstonesTests.swift` | 1 | Purge 后 Photo/metadata/membership 过滤、orderedIDs、reset |
| `ImageGalleryTests/PhotoFileReferenceIndexTests.swift` | 3 | symlink 目录 canonical 一致、仅收录 file URL、别名去重 |
| `ImageGalleryTests/OriginalEditRetentionTests.swift` | 6 | hold+pin+discard、拒绝非法路径、保留数据库引用文件、坏 journal 保留、symlink 目录 retained、releaseAfterPurge |
| `ImageGalleryTests/LibraryMutationPublicationTests.swift` | 4 | Transaction 跨 context 发布、Purge 仅同 container、unsaved 改动检测与 rollback、draft 保护选区 |
| `ImageGalleryTests/PhotoRelinkingServiceTests.swift` | 4 | stalePhoto 两种、提交中被改动 changedFile 且清理副本、成功重定位更新 photo/metadata 并清 journal |

## 执行方式修正（重要）

此前记录「本机无法运行单测，只能编译验证」，根因是 XCTest 测试宿主需要伪终端：在没有 TTY 的沙箱里 `xcodebuild test` 报 `Pseudo Terminal Setup Error`（`openpty: Operation not permitted`）。

可行做法是外层套一个伪终端，并允许伪终端分配：

```sh
script -q /dev/null xcodebuild -scheme ImageGallery \
  -derivedDataPath /tmp/ig-tests-dd \
  OTHER_SWIFT_FLAGS='-disable-sandbox' test-without-building \
  -only-testing:ImageGalleryTests
```

实测可正常启动测试宿主并输出 Swift Testing 结果（后续收口验收应优先用这种方式，而不是只做编译验证）。

## 结果

| 项 | 结果 |
|---|---|
| 9 个新套件 | ✅ `Test run with 44 tests in 9 suites passed`（0.163s） |
| 全量单测 target | 1156 tests in 135 suites，5 个断言失败集中在 2 个既有测试（见下） |
| `run-static-analysis.py` | ✅ PASS |
| `release-gate.rb` | 仅既有 2 处 C6（`AlbumOverviewView.swift:595`、`PhotoListView.swift:322`，均为在途改造新增代码） |
| `build-for-testing` | ✅ TEST BUILD SUCCEEDED（隔离 DerivedData 已清理） |

全量单测中的 2 个失败均为测试滞后于在途改造，与本次补测无关，收入改造收口清单：

- `ImageGalleryTests/ContentViewModelStateTests.swift:191` —— 仍断言 `grid.currentViewTitle == "全部照片"`，改造已改标题文案。
- `ImageGalleryTests/Phase6PresentationPolicyTests.swift:10-13` —— 仍断言 `SettingsLayoutMetrics` 为 680/440/740/480，改造已调整窗口尺寸。

## 过程中发现的既有瑕疵（P2，未改动生产代码）

`ImageGallery/Services/PhotoFileReferenceIndex.swift:16-22` 的注释承诺「叶子不存在时也能 canonicalize 父目录」，但 Foundation 的 `URL.resolvingSymlinksInPath()` 对不存在的叶子完全不解析：叶子缺失时 `/var/.../link/a.jpg` 与 `/var/.../real/a.jpg` 保持两种拼写，叶子存在时才一致。当前调用点（导入恢复、重定位清理、原始稿保留）只作用于已存在文件，风险低；建议改为先解析父目录再拼 `lastPathComponent`，并补「叶子不存在」的测试。

测试假设修正：`URL(fileURLWithPath: "relative")` 会被 Foundation 解析为基于当前目录的绝对路径，无法用来验证「拒绝相对路径」，已改用非 file URL 用例；symlink canonical 断言需先创建真实叶子文件。

## 提交范围

本提交只包含上述 9 个新测试文件与本证据文件，未修改任何生产代码、schema、本地化文案或改造中的文件。
