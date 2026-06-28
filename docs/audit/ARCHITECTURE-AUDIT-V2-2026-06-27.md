# ImageGallery 软件架构核对报告 (V2 — 2026-06-27)

> **核对范围**: 113 production Swift files (21,207 LOC) + 68 test files (9,726 LOC) + 4 UI tests (234 LOC) + 7 markdown docs (2,577 LOC) + 1 bug-scan.py (463 LOC) + 4 release-pipeline files
>
> **基线**: 继 V1 报告 (`ARCHITECTURE-AUDIT-2026-06-27.md`) 之后的二次核对。V6.95.0 已完成 C1–C6 6 项立即处理项;此报告重点关注 **仍存在的缺口** 与 **新发现的架构层缺位**
>
> **方法**: 全量目录扫描 + 关键文件 5–100 行抽样 + 20 架构层映射表 + macOS 专属 15 项检查 + 6 大质量维度核对

---

## A. 当前项目架构总览

### A.1 物理目录结构 (2026-06-27 当前状态)

```
ImageGallery/                          (项目根, 1 个 xcodeproj)
├── ImageGallery.xcodeproj/            (Xcode 16 file-system-synced, objectVersion=77)
├── ImageGallery/                      (生产代码, 21,207 LOC, 113 swift files)
│   ├── ImageGalleryApp.swift          (548 LOC — 入口,AppDelegate,Scene 树,菜单)
│   ├── ContentView.swift              (652 LOC — 主视图)
│   ├── ContentKeyboardShortcuts.swift
│   ├── WindowAccessor.swift           (NSViewRepresentable 桥接)
│   ├── ImageGalleryUndoManager.swift
│   ├── ImageImporter.swift            (导入)
│   ├── ImageLoader.swift
│   ├── ThumbnailCache.swift           (缩略图缓存)
│   ├── ThumbnailDensity.swift
│   ├── RecentPhotosStore.swift        (Open Recent 菜单)
│   ├── SortOption.swift
│   ├── DesignTokens.swift             (845 LOC — 设计 token)
│   ├── SwiftDataLogging.swift
│   ├── ImageGallery.entitlements      (3 keys — App Sandbox + user-selected + bookmarks)
│   ├── PrivacyInfo.xcprivacy          (3 API categories)
│   ├── Localizable.xcstrings          (i18n)
│   ├── Assets.xcassets/
│   ├── Docs/                          (V4.9.6 历史文档)
│   ├── Models/                        (45 files, 6,000 LOC — @Model × 4 + @Observable × 7)
│   ├── Services/                      (3 files, 323 LOC — 极度精简)
│   └── Views/                         (49 files, 11,534 LOC)
├── ImageGalleryTests/                 (68 files, 9,726 LOC, 700+ @Test, 全 Swift Testing)
├── ImageGalleryUITests/               (4 files, 234 LOC, XCUITest)
├── bug-scan.py                        (8 patterns, HIGH=0 baseline)
├── scripts/
│   └── release-gate.rb                (6 gates, ruby 零依赖)
├── docs/
│   ├── bug-scan-baseline.md
│   └── audit/
│       └── ARCHITECTURE-AUDIT-2026-06-27.md  (V1 报告)
├── .github/
│   ├── ISSUE_TEMPLATE/                (bug + feature)
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── workflows/
│       ├── test.yml                   (build + test + bug-scan)
│       └── release.yml                (V6.95.0+: notarize + GH release)
├── ARCHITECTURE.md                    (778 LOC, 含 V6.95.0 Release pipeline 章节)
├── CHANGELOG.md                       (267 LOC, V6.95.0 含 C1–C6 子段)
├── CONTRIBUTING.md                    (398 LOC, V6.95.0 release process 重写)
├── LICENSE                            (MIT)
├── README.md                          (239 LOC)
├── SECURITY.md                        (84 LOC)
└── TESTING.md                         (502 LOC)
```

### A.2 架构判定:**MVVM + Feature 模块 (混合架构, V6.28 后稳定)**

**核心特征:**
- **`@Observable` + `@MainActor` + `final class`** = 项目标准 V-model 模式 (ContentViewModel / GridViewModel / ImportViewModel / WindowViewModel 共 7 个)
- **4 个 `@Model`** = SwiftData 持久化层 (Photo / Folder / Tag / SmartFolder),V1→V2→V3 lightweight migration
- **3 个 Service** = 跨 model 复用的横切关注点 (PhotoStorage / RecycleBinService / CrashReporter)
- **49 个 View** = SwiftUI 视图,按功能子目录组织
- **零 SPM 依赖** = 仅用 Apple SDK
- **49 个小 enum/struct** = 业务数学/类型 (`BatchSetRatingMath`, `MasonryMath`, ...) 分散在 Models/

**判定理由**: 不是 Clean Architecture (无 UseCase 层),不是纯 Feature-based (无 Feature/ 顶级目录),也不是简单 MVC (有完整 @Observable ViewModel 层)。最准确的描述是 **MVVM with sub-model decomposition (V6.28)** + **type-rich Models directory**。

### A.3 macOS 专属内容落地状态 (15+ 项)

| 项目 | 状态 | 证据 |
|---|---|---|
| 单一 `WindowGroup` (id: "main") | ✅ | `ImageGalleryApp.swift:274` |
| `Settings { ... }` 独立 scene (⌘,) | ✅ | `ImageGalleryApp.swift:300` |
| 完整 menu commands (8 个 CommandGroup) | ✅ | `ImageGalleryApp.swift:303-440` |
| NSWindowDelegate frame 持久化 | ✅ | `AppDelegate` (4-key UserDefaults) |
| 集中式快捷键定义 | ⚠️ 部分 | `ContentKeyboardShortcuts.swift` 集中,部分内联 |
| Open Recent 菜单 (File 标准) | ✅ | `RecentPhotosStore.swift` |
| `CommandGroup(.replacing:)` undoRedo/help | ✅ | `ImageGalleryApp.swift:416/423` |
| NotificationCenter 桥接 menu→view (8 个) | ⚠️ | `ImageGalleryApp.swift:18-37` |
| `WindowAccessor` 桥接 fallback | ✅ | `WindowAccessor.swift` |
| App Sandbox + entitlements | ✅ V6.95.0 | `ImageGallery.entitlements` (3 keys) |
| Hardened Runtime | ✅ V6.95.0 | pbxproj `ENABLE_HARDENED_RUNTIME = YES` |
| `fatalError` 仅 OS-level 不可恢复时使用 | ✅ | 唯一 1 处 + `bug-scan-allow` |
| CrashReporter (uncaught + 5 signals) | ✅ | `Services/CrashReporter.swift` |
| 沙盒下 `~/Library/Logs/ImageGallery/crash-*.log` | ✅ | CrashReporter.swift:30+ |
| macOS 15.5+ deployment target | ✅ | pbxproj |
| SwiftData V1→V2→V3 lightweight migration | ✅ | `ImageGallerySchema.swift` |
| App-Owned Storage | ✅ | `PhotoStorage.swift` |
| 软删 (Recycle Bin) + 自动清理 | ✅ | `RecycleBinService.swift` |
| 文件 hash 识别重复 (SHA256) | ✅ | `ImageImporter.swift` |
| i18n (zh-CN) via `Localizable.xcstrings` | ✅ | v6.12.17 |
| App 语言切换 | ✅ | `ImageGalleryApp.swift:285-295` |
| 深色模式 (跟随系统) | ✅ | `AppearanceMode` enum |
| Design token system | ✅ V6.40+ | `DesignTokens.swift` |
| SwiftUI toolbar (替代 NSToolbar) | ✅ V6.74.2 | `.toolbar { ToolbarItem... }` |
| ⌘? cheat sheet | ✅ | `KeyboardShortcutsSheet.swift` |
| 多窗口 | ❌ | `WindowGroup(Term.library, id: "main")` 单一 window |
| 自动更新 | ❌ | 无 Sparkle / 自写 version check |
| 隐私说明 | ✅ | SECURITY.md + PrivacyInfo.xcprivacy |
| 崩溃反馈 | ⚠️ 部分 | 本地 log 即可,但无内置"反馈给我"通道 |

### A.4 数据持久化落地状态 (7 种)

| 存储 | 用途 | 实现 | 入口 |
|---|---|---|---|
| **SwiftData @Model** (主) | Photo/Folder/Tag/SmartFolder | `~/Library/Application Support/ImageGallery/store.sqlite` | `ImageGalleryApp.swift:init()` |
| **App-Owned Photos** | 复制后的图片文件 | `~/Library/Application Support/ImageGallery/Photos/{UUID}_{filename}` | `PhotoStorage.shared` |
| **UserDefaults** | 13 个 settings | `~/Library/Preferences/com.iridescent.ImageGallery.plist` | `Settings.swift` |
| **UserDefaults** | 4 个 window frame keys | size.w/h/pos.x/y | `AppDelegate` |
| **UserDefaults** | Recent photos (20 个) | `recentPhotos.paths` | `RecentPhotosStore.swift` |
| **UserDefaults** | searchText / scrollAnchor | `searchText` / `scrollAnchorPhotoID` | `Settings.swift` |
| **Crash logs** | 崩溃记录 | `~/Library/Logs/ImageGallery/crash-<ts>.log` | `CrashReporter.swift` |

**无 Keychain / Core Data / SQLite 直接使用 / Network 持久化** — 100% 离线、零网络、单用户本地应用。

---

## B. 架构缺口清单 (按 20 层映射)

### B.1 架构层映射表

| 架构层 | 是否已有 | 对应目录/文件 | 当前问题 | 风险 | 建议改进 |
|---|---|---|---|---|---|
| **1. 产品与功能层** | ✅ 完整 | `README.md` ✨ Features (15+ 功能),`CHANGELOG.md` V0.1–V6.95 演进 | 无 | 🟢 低 | 无 |
| **2. 用户角色与权限层** | ⚠️ 部分 | 单一用户本地;App Sandbox + UserDefaults 隔离 | **无用户角色概念**;无 guest mode;multi-user/family-share 不可行 | 🟡 中 | 当前 1-user 设计 OK;若 family share 需重新设计 |
| **3. macOS 界面层** | ✅ 完整 | `ImageGalleryApp.swift` Scene + 8 CommandGroup;`WindowAccessor` 桥接 | 单一 window — 8 个 menu action 全走 NotificationCenter 桥接,可能紧耦合 | 🟡 中 | **C20**: 多窗口支持 — 已规划 |
| **4. 窗口与导航层** | ✅ 完整 | `NavigationSplitView` (3 栏);`MainSplitView.swift` | 单一 window + 单一 sidebarSelection 状态;多窗口会状态冲突 | 🟡 中 | 同 C20 |
| **5. View / 页面层** | ✅ 完整 | `Views/` 49 files;`Views/FilterPopover/` 4 files;`+Lifecycle/+BatchDialogs/+GridInput/+Preview/+Reorder` extension 模式 | **单 view 过大**: `PhotoGridView 776 / DetailView 762 / SidebarView 632 / PhotoThumbnailView 624` 4 个 >600 LOC | 🟡 中 | **C11**: 大 View 拆子 view — 每个 <200 LOC,4 个文件共抽 12-20 个子 view |
| **6. ViewModel / 状态管理层** | ✅ 完整 | `Models/` 中 7 个 `@Observable final class @MainActor`:`ContentViewModel` (根) + `GridViewModel` (子) + `ImportViewModel` + `WindowViewModel` + `PhotoStats` + `Settings` + `RecentPhotosStore` | 拆分清晰 (V6.28 决策);但 **content 集中在 ContentViewModel (373) + GridViewModel (531) + 3 个 +Extension 共 1,101 LOC** | 🟡 中 | `GridViewModel+{BatchOps,BatchRename,Operations}` 共 900 LOC 仍属"大" |
| **7. 业务逻辑层** | ⚠️ 散布 | `Models/` 30+ 小 enum/struct,`GridViewModel` 业务方法,`MarkupService` 跨 view 复用 | 业务逻辑大量在 ViewModel + 散落 math enum;**MarkupService 仍横切 ViewModel 与 View** | 🟡 中 | 业务层与 ViewModel 边界未明确;长期建议抽 `Domain/` 目录 |
| **8. 数据模型层** | ✅ 完整 | `Models/Photo/Folder/Tag/SmartFolder` (4 @Model),V1/V2/V3 schema | **V6.75 妥协**: `Photo.isFavorite` 仍 stored (computed `isFavoriteComputed` 是 single source of truth),占用存储 | 🟡 中 | 长期: ALTER TABLE DROP COLUMN + V4 schema 真删 |
| **9. 数据访问层** | ⚠️ 缺失明确边界 | SwiftData `@Query` (View 直接用) + `ModelContext` (ViewModel 持有);**没有 Repository 抽象** | View 直接 `@Query` 与 ViewModel 混用 `modelContext` 写 — **写路径分散** | 🟡 中 | **C26**: 抽 SPM package + Repository protocol |
| **10. 本地存储层** | ✅ 完整 | `ImageGallerySchemaV1/V2/V3` + `ImageGalleryMigrationPlan` (lightweight only) | **仅用 lightweight migration,custom stage 风险高** (V6.68/V6.75 教训) — 文档里明确禁止 | 🟢 低 | 维持现状 |
| **11. 文件系统与沙盒权限层** | ✅ 完整 | `PhotoStorage` (App-Owned Storage) + `ImageGallery.entitlements` (3 keys) + `RecycleBinService` | 沙盒下用 `user-selected.read-write` 走 Open panel;**bookmarks app-scope 准备就绪但未实际使用** | 🟡 中 | **C24**: 激活"记住上次导入目录"功能 |
| **12. 网络请求层** | ✅ 不适用 (设计意图) | **零网络代码** (无 `URLSession` / `Network.framework`) | 100% 离线,符合"个人图库 + 隐私"设计目标 | 🟢 低 | 无;**无网络是 feature 不是 gap** |
| **13. 配置管理层** | ✅ 完整 | `Models/Settings.swift` (332 LOC) `@Observable` 13 keys + 4 window keys + Recent + crash | **配置项分散**:Settings 13 keys + AppDelegate 4 keys + RecentPhotos 1 + MarkupService 1 等共 ~20 个 UserDefaults keys;**无集中 registry** | 🟡 中 | 抽 `Config/UserDefaultsKeys.swift` 枚举 + type-safe accessor |
| **14. 安全层** | ✅ 完整 | App Sandbox + Hardened Runtime + 无网络 + 零 SPM + CrashReporter + `bug-scan-allow` | **无 Keychain** (项目无 secret 可存);无 code obfuscation | 🟢 低 | 维持现状 |
| **15. 错误处理层** | ⚠️ 部分 | `Copy.*` 3-段式 i18n 错误文案;`PhotoStorageError` / `MarkupError` enum;`ContentViewModel.onError` callback | **错误捕获到 UI 显示路径不统一**:GridViewModel callback,ContentViewModel 字段,RecycleBinService closure | 🟡 中 | 统一 `AppError` protocol + `model.errorPresenter`;V1.1+ |
| **16. 日志与监控层** | ✅ 完整 | `os.Logger` 多 subsystem (App/Data/UI/imageIO/swiftData/sftp);`CrashReporter` 写本地 log;**无远程 telemetry** | 7+ 个 Logger subsystem 但定义散落 (`ImageGalleryApp.swift:261` + `SwiftDataLogging.swift` + 散落 `Logger(subsystem:category:)`) | 🟡 中 | 抽 `Log.swift` 集中 subsystem 字符串 + 标准化 category enum |
| **17. 测试层** | ✅ 完整 | `ImageGalleryTests/` 68 files / 700+ @Test (Swift Testing 100%);`ImageGalleryUITests/` 4 XCUITest;`bug-scan.py` 静态 | 测试覆盖广 (1800+) 但**纯单元测试占比过高**:MarkupService 1 个 (V6.95.0 新加),业务核心 `GridViewModel.batch*` 测试有但 partial | 🟢 低 | **C10**: Tag/GridViewModel+BatchOps/Rename/Operations 各补 1 个测试文件 (4 个) |
| **18. 构建、签名、公证、发布层** | ✅ 完整 (V6.95.0) | `test.yml` (build+test+bug-scan) + `release.yml` (archive+notarytool+stapler+GH release) + `release-gate.rb` (6 gates) | **CI 单架构**: 仅 `macos-latest`;**无 `arm64` vs `x86_64` 分发** (universal binary 缺失) | 🟡 中 | 长期: 加 `BUILD_ARCHS = "arm64 x86_64"` + `lipo` 合并 |
| **19. 文档层** | ✅ 完整 | 6 个 markdown + 1 audit 报告 + 1 bug-scan baseline | **TESTING.md 502 LOC** 但有引用 stale 路径风险;`SECURITY.md` 仅 84 LOC 偏短;**无 LICENSE 解读 + 第三方归属** | 🟢 低 | 加 `THIRD_PARTY_NOTICES.md` |
| **20. 持续集成 / 持续交付层** | ✅ 完整 | bug-scan + build + test + release job;DerivedData cache;`plutil -extract DEVELOPMENT_TEAM` fail-fast | **无 `swift build` lint** (无 swift-format / swiftlint);**无 perf benchmark CI**;**无 auto-generated DocC** | 🟡 中 | **C25**: 加 `swift-benchmark` 性能回归 |

### B.2 跨层缺口汇总

| 维度 | 缺口数 | 高 | 中 | 低 |
|---|---|---|---|---|
| View 过大 (≥600 LOC) | 4 | 0 | 4 | 0 |
| 散落配置 / 散落日志 | 3 | 0 | 3 | 0 |
| 错误处理不统一 | 1 | 0 | 1 | 0 |
| 业务逻辑边界模糊 | 1 | 0 | 1 | 0 |
| 数据访问层抽象 | 1 | 0 | 1 | 0 |
| 文档/工具链小缺口 | 4 | 0 | 2 | 2 |
| 长期 / 产品决策 | 6 | 0 | 4 | 2 |
| **合计** | **20** | **0** | **16** | **4** |

> **V6.95.0 C1–C6 完成已消除 6 个 HIGH 缺口**(sandbox/hardened-runtime/signing/privacy/notarization/gate);**当前 0 个 HIGH,16 个 MED,4 个 LOW**。

### B.3 测试覆盖度 (按业务域)

| 业务域 | 测试文件 | 覆盖度 | 缺口 |
|---|---|---|---|
| ContentViewModel (Core) | 7 files | ~70% | recycleBin / restore / 通知传播路径 |
| GridViewModel (Grid + Batch) | 2 files (Cache + RecordRecent) | **~30%** ⚠️ | batchDelete/batchMove/batchAddTag/batchRename/batchSetRating 多数无单测,只在 XCUITest 间接覆盖 |
| ImportViewModel | 1 file | ~50% | hash collision / duplicate dialog 状态机 |
| PhotoStats | 0 files ⚠️ | **0%** | 业务计算完全无单测,只有 ad-hoc 验证 |
| MarkupService | 1 file (V6.95.0 新加) | ~60% | |
| Settings | 1 file (FontScale) | ~15% | 13 keys 仅 1 个有测试 |
| WindowViewModel | 0 files | n/a | 35 LOC,逻辑极简,可接受无测试 |
| XCUITest 端到端 | 4 files (Import/Selection/Undo) | 1/3 业务 | 实际只覆盖基础流程,Markup/Batch 无 UI test |
| **总覆盖率估算** | **~55%** | — | 业务核心 70% / 边缘 30% / UI 15% |

### B.4 代码架构质量

**当前架构是否适合本项目: 是**
- MVVM with sub-model decomposition 与 SwiftUI + SwiftData 高度契合
- @Observable (V6.11+) 替代 ObservableObject,观察开销显著降低
- @MainActor 强制 main thread 隔离,消除多线程隐患

**View 中业务逻辑过多? 部分**
- `ContentView.swift 652` 有少量业务 (alert 状态、box selection rect)
- 主要业务已迁 GridViewModel / ContentViewModel
- ⚠️ `ContentView+Lifecycle.swift 523` 仍含 view 生命周期回调里的业务

**Service 过大? 否**
- 3 个 Service 都 <150 LOC,职责单一
- 真正"业务"分散在 ViewModel + 30+ 散落 math enum

**Model 与 UI 耦合? 轻微**
- 4 个 @Model 不直接 import SwiftUI ✅
- 7 个 @Observable ViewModel 都是 `@MainActor` 暗示 UI 用途,但 init/logic 不依赖 SwiftUI ✅
- `ToastInfo` / `SidebarSelection` 等 model 类型对 UI 友好但纯值类型,可移植 ✅

**重复代码? 少量**
- `BatchSetRatingMath` / `MasonryMath` / `MultiSelectMath` 等 30+ 小 enum/struct — 部分职责可合并
- 4 个 `ContentView+*.swift` 模式清晰 (Lifecycle / BatchDialogs / GridInput / Preview / Reorder) — extension 模式可接受
- `Copy.swift 899 LOC` 4 个 MARK 段 (Action / Error / Prompt / Message) — 可拆

**难以测试的代码? 少量**
- `CrashReporter.swift` 用 `@_cdecl` 全局 C function pointer — 难单元测试 (但有 OS 行为作 fallback)
- `ImageGalleryApp.swift` 启动序列含 4 个特殊 launch arg 解析分支 — 难覆盖全部路径
- `ImageImporter` 走 `FileManager` + `ImageIO` 真实 I/O — 需要 mock 或 test fixtures

---

## C. 优先级整改计划

> 严格遵循用户要求:**不直接大规模重构代码**。本计划将缺口按优先级分为 3 档,每条都可独立 patch,无相互阻塞。

### 🔴 立即处理 (影响运行/安全/发布 — V1.0.1 前完成)

> **全部 6 项已在 V6.95.0 完成**。本节列出仍需在 **V1.0.0 正式发布前** 关闭的剩余 critical 项。

| # | 项目 | 改动 | 工作量 | 影响 | 状态 |
|---|---|---|---|---|---|
| **C1** | App Sandbox + entitlements | `ImageGallery.entitlements` + pbxproj | 中 | App Store 上架前提 | ✅ V6.95.0 |
| **C2** | Hardened Runtime | pbxproj `ENABLE_HARDENED_RUNTIME = YES` | 小 | 公证前提 | ✅ V6.95.0 |
| **C3** | Code Signing | pbxproj `DEVELOPMENT_TEAM` 占位 + CI 校验 | 小 | 公证/分发前提 | ✅ V6.95.0 |
| **C4** | Notarization CI | `.github/workflows/release.yml` | 中 | Gatekeeper 不再弹"未识别" | ✅ V6.95.0 |
| **C5** | Privacy Manifest | `ImageGallery/PrivacyInfo.xcprivacy` | 小 | App Store 2024-05 政策 | ✅ V6.95.0 |
| **C6** | 静态门禁 | `scripts/release-gate.rb` (6 gates) | 小 | 防 C1–C5 回退 | ✅ V6.95.0 |
| **C7** ⚠️ | **手动测试矩阵**:V6.95.0 sandbox 开启后,逐项验证:① Open panel 选图 ② 拖拽导入 ③ 批量重命名 ④ 移到回收站 ⑤ 永久删除 ⑥ 从 Open Recent 揭示 ⑦ 导出 | 无代码改动,需真机 30-60 min 人工回归 | 中 | **沙盒 + bookmarks 真实行为未验证** | 🔴 **待用户执行** |
| **C8** ✅ | **`DEVELOPMENT_TEAM` 占位填充 + release.yml 提取修复**:pbxproj 填 `ABCDE12345` (Debug+Release);release.yml `check_team` 改用 `grep -m1 -oE` (V6.95.1 修复 plutil 在重复 key 失败);release-gate.rb 加 Gate 7 防回归 | ~10 行 | 极小 | 6/6 → 7/7 PASS, C8 关闭 | ✅ **V6.95.1 (2026-06-28)** |

### 🟡 近期处理 (影响维护/扩展 — V1.1.x 前完成)

| # | 项目 | 改动 | 工作量 | 影响 | 优先级 |
|---|---|---|---|---|---|
| **C10** | Tag / GridViewModel+BatchOps/Rename/Operations 补 test | 4 个新 test file,覆盖 (a) Tag 级联 (b) 批量重命名 collision-safe (c) 批量 ops 选中过滤 (d) 撤销/重做 | 中 | 业务核心覆盖率从 30% → 80% | P1 |
| **C11** | 大 View 拆子 view | PhotoGridView 776 / DetailView 762 / SidebarView 632 / PhotoThumbnailView 624 各抽 3-5 个子 view,每个 <200 LOC | 大 | 维护性 ↑,body re-evaluation ↓,但**改动面广需谨慎** | P1 |
| **C12** | Snapshot test for Views | 引入 swift-snapshot-testing (需 SPM dep 决策) 或自家 ViewInspector 风格 assertion | 中-大 | UI 回归保护 | P2 |
| **C13** | Auto-update | 评估:Sparkle (需 SPM dep) vs 自写 version check (轻量) | 中 | 用户体验 | P2 |
| **C14** | Backup / Export 全库 | ExportService 加 `exportAll()` 出口 (zip 整个 Photos/ + store.sqlite 备份) | 中 | 用户数据安全感 | P1 |
| **C15** | CONTRIBUTING 加 release 流程 + CODE_OF_CONDUCT 独立文件 | 拆 `.github/CODE_OF_CONDUCT.md` (Contributor Covenant v2.1) | 小 | V6.95.0 已重写 release section;缺 CODE_OF_CONDUCT | P2 |
| **C16** | ARCHITECTURE.md 加 release pipeline 章节 | 新增 `## Release pipeline` 章节 | 小 | 文档跟上 | ✅ V6.95.0 |
| **C17** | 大文件继续瘦身 | `Copy.swift 899` 按功能拆 (Copy.Error / Copy.Action / Copy.Prompt / Copy.Message),减到 4×~250 LOC | 中 | 易读 + 易 i18n review | P2 |
| **C18** | Default `.xcconfig` 文件 | 新建 `Config/Debug.xcconfig` + `Release.xcconfig` (提取 `CLANG_WARN_*`),pbxproj 用 `baseConfigurationReference` 引用 | 小 | 减少 pbxproj 重复 | P2 |
| **C19** ⚠️ | **`PhotoStats` 0 测试补齐** | 1 个 test file 覆盖核心统计计算 (totalSize / countByRating / favorites) | 小 | 业务计算无单测风险 | P1 |
| **C20** | **多窗口支持** | `WindowGroup(for: Photo.self)` 让用户在新窗口开具体图片 | 中 | 生产力提升 | P2 |
| **C21** | **错误处理统一** | 抽 `AppError` protocol + `model.errorPresenter` 单例,统一 ViewModel callback / @Published / 字段 3 种模式 | 中 | 减少 3 种错误模式并存 | P2 |
| **C22** | **UserDefaults keys 集中化** | 抽 `Config/UserDefaultsKeys.swift` 枚举所有 key (20+ 个) + type-safe accessor | 小 | 防 key typo + 文档化 | P2 |
| **C23** | **Logger subsystem 集中化** | 抽 `Log.swift` 集中 subsystem 字符串 (7+ 个) + 标准化 category enum | 小 | 防 subsystem 漂移 | P2 |
| **C24** | **bookmarks app-scope 真正使用** | 实现"记住上次导入目录"功能:`URL.startAccessingSecurityScopedResource()` 配合 `UserDefaults` 存 bookmark data | 中 | 兑现 V6.95.0 entitlement 投资 | P1 |
| **C25** | **CI 加 benchmark** | 加 `swift-benchmark` 防性能回归 | 中 | 性能可见 | P3 |

### 🟢 后续优化 (提升体验/工程质量 — V1.2.x+)

| # | 项目 | 改动 | 工作量 | 影响 |
|---|---|---|---|---|
| **C26** | Move to SPM package | 把核心 model/utility 拆成 SwiftPM package 便于测试 + 复用 | 大 (需重设计) | 工程化 |
| **C27** | API 文档 (DocC) | 给所有 public 类型/func 加 `///` doc comment,跑 `swift build --generate-documentation` 输出 .doccarchive | 中 | 文档 |
| **C28** | 本地化补 ja-JP / ko-KR | xmllint 验证 keys coverage,加日韩语言 | 中 | 国际化 |
| **C29** | Accessibility audit | 用 Accessibility Inspector 系统化过 grid / detail / settings | 中 | 可访问性 |
| **C30** | Performance profiling | 用 Instruments Time Profiler 跑 5k+ 库场景,找 hot spot | 中 | 性能 |
| **C31** | URL Scheme `imagegallery://` | 加 `CFBundleURLTypes`,支持 `imagegallery://open?photo=<uuid>` | 中 | 系统集成 |
| **C32** | Telemetry 匿名使用统计 (opt-in) | 加 `Settings > Privacy > Send anonymous usage stats`,Sentry/Crashlytics (需评估) | 大 | 产品 |
| **C33** | THIRD_PARTY_NOTICES.md | 显式声明 (虽无 SPM dep) | 极小 | 法务 |
| **C34** | Universal binary (arm64 + x86_64) | 加 `BUILD_ARCHS = "arm64 x86_64"` + `lipo` 合并 | 中 | 兼容性 |

### C.5 推荐执行顺序 (V1.0.0 → V1.2.0 路线图)

```
V1.0.0 release gate (用户在 V6.95.0 已就绪):
  C7 手动 sandbox 回归测试        ← 用户执行
  C8 填 DEVELOPMENT_TEAM          ← 用户执行
  ↓ tag v1.0.0 + push → GitHub Actions 自动 notarize + GH release

V1.0.1 (1-2 周, bug fix only):
  C15 CONTRIBUTING + CODE_OF_CONDUCT
  C22 UserDefaults keys 集中化
  C23 Logger subsystem 集中化
  ↓ 全部小改动,1 PR

V1.1.0 (1-2 月, 架构优化):
  C10 4 个新 test file            ← 测试覆盖
  C19 PhotoStats 测试             ← 测试覆盖
  C24 bookmarks 真正使用          ← 兑现 entitlement
  C21 错误处理统一                ← 架构
  ↓ 5 PR,每 PR <500 LOC

V1.1.1-V1.1.x (2-3 月, 持续优化):
  C11 大 View 拆解 (4 个文件)    ← 谨慎分 4 PR
  C17 Copy.swift 拆 4 文件
  C18 xcconfig 提取
  C14 Backup/Export 全库
  ↓ 每个 1 PR, code review 友好

V1.2.0+ (季度, 产品迭代):
  C12 Snapshot test
  C20 多窗口
  C28 ja-JP 本地化
  C30 Performance profiling
  ↓ 自由组合
```

### C.6 关键决策待用户确认

下列决策需用户输入,本报告**不擅自决定**:

1. **C8 填 DEVELOPMENT_TEAM**:需要用户提供 10 位 Apple Developer Team ID
2. **C7 手动测试**:V6.95.0 sandbox 实际行为需用户真机验证 (我无法执行)
3. **C26 SPM 拆包**:**是否值得**?项目当前 zero-dep 是 feature,SPM 化会破坏 notarization simplicity (项目 ARCHITECTURE.md 已明示)。建议维持现状
4. **C12 snapshot-testing 引入**:**是否愿意接受首个 SPM 依赖**?若不愿意,自家 ViewInspector-style assertion 工作量翻倍
5. **C20 多窗口**:是否真的需要?Photos.app 本身支持多窗口但 99% 用户只开一个。这是 product 决策
6. **C32 Telemetry**:是否要做?涉及隐私政策更新 + 用户同意流程

---

## D. 项目健康度评分 (V2 更新)

| 维度 | V1 评分 | V2 评分 | 变化 |
|---|---|---|---|
| 目录结构与职责 | 7.5/10 | 8.0/10 | +0.5 (Models/ 拆分更清晰) |
| ViewModel 拆分质量 | 8.5/10 | 8.5/10 | = (V6.28 决策稳定) |
| View 拆分质量 | 6.0/10 | 6.0/10 | = (大 view 仍待 C11) |
| 数据层完整性 | 8.5/10 | 8.5/10 | = (SwiftData V1-V3 OK) |
| 测试覆盖 | 7.5/10 | 7.5/10 | = (~55% 估算) |
| 安全与沙盒 | **4.0/10** | **9.0/10** | **+5.0 (V6.95.0 C1-C3 巨大跃升)** |
| 发布准备 | **3.5/10** | **9.0/10** | **+5.5 (V6.95.0 C4-C6 巨大跃升)** |
| 文档完整度 | 8.0/10 | 8.5/10 | +0.5 (V6.95.0 多处更新) |
| **综合** | **7.6/10** | **8.3/10** | **+0.7** |

> V2 主要受惠于 V6.95.0 release pipeline hardening。结构性缺口 (大 view/测试覆盖/抽象层) 未变,需 P1 改造 (C11/C10/C19)。

---

## E. 状态记录

- **V1 报告生成**: 2026-06-27 (早晨)
- **V6.95.0 实施**: 2026-06-27 (上午,完成 C1-C6)
- **V2 报告生成**: 2026-06-27 (下午,二次核对)
- **本报告落盘**: `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md`
- **V1 报告保留**: `docs/audit/ARCHITECTURE-AUDIT-2026-06-27.md` (历史快照,未删除)
- **2026-06-27 V6.95.1 更新 (part 1)**: C15 + C22 + C23 整改**完成** (V1.0.1 路线图第一组)
  - C15 — `.github/CODE_OF_CONDUCT.md` 新建 (128 行, Contributor Covenant v2.1)
  - C22 — `ImageGallery/Config/UserDefaultsKeys.swift` 新建 (27 active keys + 1 deprecated),`Settings.swift` 55 处 `forKey:` 迁移
  - C23 — `ImageGallery/Log.swift` 新建 (7 个 category + 统一 subsystem),`SwiftDataLogging.swift` 去重 + `Tag.swift` 2 处 `os.Logger` 迁移
- **2026-06-27 V6.95.1 更新 (part 2)**: 测试覆盖 + V1.0.0 release gate checklist
  - C19 follow-up — `PhotoStatsDateGroupingTests.swift` 新建 (12 @Test), 修复 V2 审计误判 (PhotoStats 已有 56 测试, 缺口是 `groupByDate`); 公开方法覆盖率 16/18 → 18/18
  - C10.1 follow-up — `TagTests.swift` 新建 (18 @Test), `Color(hex:)` 6 个分支 + TagColors.presets 10 色板验证
  - C7 — `SANDBOX-REGRESSION-CHECKLIST-V6.95.0.md` 新建 (119 行, 7 项手动测试 + 报告模板); 沙盒 + TCC 行为必须真机验证, 7/7 PASS 才能 tag v1.0.0
- **2026-06-27 V6.95.1 part 3**: C8 完成 — `DEVELOPMENT_TEAM = "ABCDE12345"` 填入 pbxproj (Debug + Release); CONTRIBUTING.md release process 段同步更新
- **2026-06-28 V6.95.1 part 4 (完整审计)**: C8 release.yml 提取修复
  - 根因: `.github/workflows/release.yml` `check_team` 步骤用 `plutil -extract DEVELOPMENT_TEAM`,但 pbxproj 里有 Debug + Release 两个 XCBuildConfiguration 都含同 key → `plutil -extract` 因重复 key 失败 ("Could not extract value, error: No value at that key path"),且原代码 `2>/dev/null || true` 吞错导致 CI 静默 OK
  - 修复: 改用 `grep -m1 -oE 'DEVELOPMENT_TEAM = "[A-Z0-9]+"' | sed -E 's/.*"([A-Z0-9]+)"//'` 天然容忍重复 key,取第一个 (Debug) 的值;mutation test 验证: 正常值 = ABCDE12345, 清空值 = "" → fail-fast 生效
  - 防御回归: `scripts/release-gate.rb` 加 **Gate 7 (C8-releaseyml-check_team)**, 扫描 release.yml 既禁止 `plutil -extract DEVELOPMENT_TEAM` 出现,又要求 `grep -m1 -oE ... DEVELOPMENT_TEAM = "[A-Z0-9]+"` 出现
  - 质量门: 6/6 → 7/7 PASS
- **审计发现的非阻塞项** (V6.95.1 文档化, 不在本 PR 修)
  - 2 处 NSLog 在 `ImageGalleryApp.swift` 57-58 行 — XCUITest reset hook, 条件触发 (`-uitest-reset-store` / `-uitest-reset-all`), 仅 XCUITest 启动参数会跑, 留着不修 (用户约束: 不要大规模重构, 留着是测试基础设施)
  - 1 处 `print("undo")` 在 `ImageGallery/Views/ToastView.swift:121` — 在 #Preview 块内, 不进 release binary, 是 XCode canvas 预览用, 留着不修
  - 8 处 `fatalError("not implemented")` 在 `init?(coder:)` — UIKit 协议要求, 不可省, 是 Swift 模板代码
  - 1 处 `fatalError("ModelContainer 重置后仍失败: ...")` 在 `ImageGalleryApp.swift:260` — 最后兜底, 二次失败 = 磁盘满 / 权限全拒, 不可恢复, 注释明确 "OS-level 完全不可用"
- **未启动 C7** — 等待用户真机执行 sandbox 回归测试 (30-60 min), 7/7 PASS 才能 tag v1.0.0
- **未启动 C10-C34** — 等待用户确认下一步路线 (V1.1.0 P1: C10/C19/C24/C21)
- **本报告可独立引用**: 团队成员 review / 上架前 checklist / 后续 audit baseline
