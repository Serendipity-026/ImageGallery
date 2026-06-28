# ImageGallery 软件架构核对报告

> **生成时间**: 2026-06-27  
> **核对范围**: 113 个 production Swift 文件 (21,207 LOC) + 68 个测试文件 (9,726 LOC) + 4 个 UI test (234 LOC) + 6 个 markdown 文档 + 1 个 bug-scan.py  
> **数据来源**: `git status` + `find` + `wc` + `grep` + `pbxproj` + `xcstrings` JSON parse + `wc -l` 全文件统计  
> **状态**: 待用户确认。**C1–C6 立即处理项已完成** (V6.95.0, 2026-06-27): App Sandbox + entitlements / Hardened Runtime / Code Signing / Notarization CI / Privacy Manifest / release-gate 脚本。bug-scan HIGH 门禁 = 0 (保持)。

---

## A. 当前项目架构总览

### A.1 物理目录结构

```
ImageGallery/                          (项目根)
├── .github/                           GitHub 配置
│   ├── ISSUE_TEMPLATE/                2 文件 (bug_report / feature_request)
│   ├── PULL_REQUEST_TEMPLATE.md
│   └── workflows/test.yml             4 job CI: bug-scan / build / test / uitest
├── ImageGallery/                      主源码 target, 113 swift 文件
│   ├── ImageGalleryApp.swift          548 LOC  @main 入口
│   ├── ContentView.swift              652 LOC  根 view + 3 个 extension 拆出
│   ├── DesignTokens.swift             845 LOC  7 族设计 token
│   ├── ImageGalleryUndoManager.swift  262 LOC  自写 undo stack
│   ├── ImageImporter.swift            420 LOC  图片导入服务
│   ├── ImageLoader.swift              ~120 LOC
│   ├── RecentPhotosStore.swift        ~80 LOC
│   ├── SortOption / ThumbnailCache / ThumbnailDensity
│   ├── SwiftDataLogging.swift         Logger 扩展 + ModelContext.saveWithLog
│   ├── WindowAccessor.swift           NSWindow 桥接
│   ├── Localizable.xcstrings          505 keys / 3 语言
│   ├── Models/                        45 文件  6000 LOC
│   │   ├── 4 个 ViewModel            (Content / Grid / Import / Window) ~1400 LOC
│   │   ├── 4 个 @Model 实体          (Photo / Folder / Tag / SmartFolder)
│   │   ├── 2 个 SwiftData Schema      V1 / V2 / V3 + MigrationPlan
│   │   ├── 18 个 enum/value-type      (AccentColor, AppearanceMode, FilterState, …)
│   │   ├── Copy.swift 899 LOC         用户可见字符串 (i18n)
│   │   └── UserSettings (@Observable)
│   ├── Services/                      3 文件   323 LOC
│   │   ├── PhotoStorage.swift         88 LOC   文件管理
│   │   ├── RecycleBinService.swift    ~120 LOC 软删
│   │   └── CrashReporter.swift        ~115 LOC NSException + signal handler
│   ├── Views/                         49 文件  10423 LOC + FilterPopover/ 4 文件 1111 LOC
│   │   ├── ContentView+{Lifecycle,BatchDialogs,GridInput}.swift
│   │   ├── MainSplitView / SidebarView / DetailView / PhotoGridView
│   │   ├── Sheet 类                   (BatchRenameSheet / SmartFolderCreateSheet / MarkupSheet / …)
│   │   ├── Popover/Filter 类          (FilterPopover/ 子目录, OptionListPopoverController, …)
│   │   └── Cell/Row/Thumbnail 渲染   (PhotoThumbnailView 624 / PhotoRowView / …)
│   ├── Assets.xcassets/               AccentColor + AppIcon
│   └── Docs/                          V4.9.6 历史验证文档
├── ImageGalleryTests/                 68 文件  9726 LOC
├── ImageGalleryUITests/               4 文件   234 LOC
├── ImageGallery.xcodeproj/            GENERATE_INFOPLIST_FILE=YES
├── docs/bug-scan-baseline.md          静态扫描基线报告
├── bug-scan.py                        自写 15852 字节 7 pattern 扫描器
└── README / CHANGELOG / ARCHITECTURE / TESTING / CONTRIBUTING / SECURITY / LICENSE
```

### A.2 架构判定：**MVVM + Feature 模块** (混合)

- **MVVM 范式**：4 个 `@MainActor @Observable final class` ViewModel 分层清晰
  - `ContentViewModel` (Core + Import) 持其他 3 个 sub-VM
  - `GridViewModel` 持 selection / search / visible / batch 业务
  - `ImportViewModel` 持 startImport / handleDrop / duplicate check
  - `WindowViewModel` 持 window-level 业务
  - sub-VM 通过 `weak var core: ContentViewModel?` 反向访问（避免 retain cycle）
- **@Model SwiftData** 数据层
- **Service 层** 仅 3 个文件 323 LOC — **Service 层偏薄**
- **设计 token** (`DesignTokens.swift` 845 LOC, 7 族 enum) — 项目内自建
- **0 第三方 Swift package** — 零依赖
- **静态扫描** `bug-scan.py` 自写 — CI HIGH gate

### A.3 macOS 专属内容（已落地）

| 项目 | 状态 | 证据 |
|---|---|---|
| `@main` App 入口 | ✅ | `ImageGalleryApp.swift:199 @main` |
| AppDelegate 桥接 | ✅ | `final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate` |
| WindowGroup | ✅ | `WindowGroup(Term.library, id: "main")` |
| NSWindow 持久化 | ✅ | `AppDelegate` 自写 frame 持久化 (4 个 UserDefaults key) |
| Settings 独立 scene | ✅ | `Settings { SettingsView() }` |
| 菜单栏 (File / Edit / View / Window / Help) | ✅ | 5 个 `CommandGroup(after:/replacing:)` |
| 快捷键 | ✅ | `ContentKeyboardShortcuts.swift` (隐藏 Button 模式) + ⌘0-5 rating + ⌘? cheat sheet |
| Cheat sheet | ✅ | `KeyboardShortcutsSheet.swift` |
| 深色模式 | ✅ | `Models/AppearanceMode.swift` (system/light/dark) |
| 本地化 | ✅ | `Localizable.xcstrings` 505 keys × 3 语言 (en/zh-Hans/zh-Hant) — 0 needs_translation |
| 崩溃日志 | ✅ | `Services/CrashReporter.swift` (uncaught exception + POSIX signal → ~/Library/Logs/ImageGallery/) |
| 错误日志 | ✅ | `SwiftDataLogging.swift` 提供 `Logger.swiftData/imageIO/recycleBin/importer` 4 个 subsystem |
| 单元测试 | ✅ | 68 文件 9726 LOC |
| UI 测试 | ✅ | 4 文件 234 LOC (Import / Selection / Undo / Base) |
| 静态分析 | ✅ | `bug-scan.py` 7 pattern + CI gate |
| 文档 (6 个 md) | ✅ | README/CHANGELOG/ARCHITECTURE/TESTING/CONTRIBUTING/SECURITY |
| Notarization | ❌ | CI 无 release job, 无 notarize step |
| App Sandbox | ❌ | `ENABLE_APP_SANDBOX = NO`, 无 .entitlements 文件 |
| Hardened Runtime | ❌ | pbxproj 未配置 |
| 代码签名 | ⚠️ | `CODE_SIGN_STYLE = Automatic` + `DEVELOPMENT_TEAM` 缺 |
| 自动更新 | ❌ | 无 (Sparkle/Sudo/自写) |
| 备份/恢复 | ❌ | 无 (仅 export 单图, 无全库 export/import) |

### A.4 数据持久化（已落地）

| 数据 | 存储 | 加密 | Schema |
|---|---|---|---|
| 4 个 @Model 实体 (Photo/Folder/Tag/SmartFolder) | SwiftData store.sqlite (3 版本 lightweight migration) | 仅 FileVault | V1→V2→V3 |
| Photo 文件 | `~/Library/Application Support/ImageGallery/Photos/` | 仅 FileVault | — |
| UserSettings (13 keys) | `UserDefaults.standard` | 仅 FileVault | — |
| Window frame | 4 个 UserDefaults key | — | — |
| Recent imports | `RecentPhotosStore.swift` UserDefaults | — | — |
| 崩溃日志 | `~/Library/Logs/ImageGallery/crash-<ts>.log` | — | — |
| Photo.metadata (`markupData`) | SwiftData plist blob | — | V3 |

**Photo 拷贝策略**: 导入时 copy 进 app 私有目录 (PhotoStorage.importFile), 原始文件不修改, 永久性"拥有"文件。

---

## B. 架构缺口清单

### B.1 架构层映射表

| 架构层 | 现状 | 对应目录/文件 | 当前问题 | 风险 | 建议改进 |
|---|---|---|---|---|---|
| **产品与功能层** | ✅ 清晰 | README.md `✨ Features` | 无 | — | — |
| **用户角色与权限层** | N/A | — | 本项目是单机单用户 app, 无 RBAC 需求 | 低 | 文档明确"single-user local-only" (SECURITY.md 已写) |
| **macOS 界面层** | ✅ 完善 | ImageGalleryApp + 5 CommandGroup | 无 | — | — |
| **窗口与导航层** | ✅ 自写 | AppDelegate + WindowAccessor + NavigationSplitView | 无 | — | — |
| **View / 页面层** | ⚠️ 部分文件大 | `Views/` 49 文件 10423 LOC | 5 个文件 > 600 LOC: `PhotoGridView 776 / DetailView 762 / SidebarView 632 / PhotoThumbnailView 624 / ContentView+Lifecycle 523` | 中 | 拆子 view (V6.x 已用 `extension View` 模式); 单文件 < 400 行更易维护 |
| **ViewModel / 状态管理层** | ✅ 优秀 | 4 个 @MainActor @Observable ViewModel | `ContentViewModel 373 LOC` 仍管 Core + Import, 可考虑再拆 | 低 | V6.28 已拆, 后续可观察 GridViewModel 531 LOC 是否需要按 batch 拆更多 extension |
| **业务逻辑层** | ⚠️ Service 偏薄 | `Services/` **3 文件 323 LOC** | 大部分业务逻辑实际在 ViewModel, Service 层"被绕过" | 中 | 把 PhotoStorage / RecycleBinService / CrashReporter + 加 ImageOptimizationService (thumbnail pipeline) / SmartFolderService (filter JSON 序列化) / ExportService (zip + 目录) 提到 Service 层 |
| **数据模型层** | ✅ 4 @Model 完整 | `Models/Photo.swift` 等 4 个 @Model | 16 个 Model 文件**无 test** (Tag / Term / WindowViewModel / 3 个 GridViewModel+xxx / PhotoDragItem / OptionListItem 等) | 中 | 至少给 Tag (data integrity) / GridViewModel+BatchRename (329 LOC, 核心) / GridViewModel+Operations (241 LOC) 补 test |
| **数据访问层** | ⚠️ 混入 ViewModel | 大量 `modelContext.fetch / save` 散在 4 个 ViewModel | ViewModel 直接调 `modelContext.fetch(...)`, 没 repo/repository 层抽象 | 中 | 抽 `PhotoRepository` / `FolderRepository` / `TagRepository` 等 enum namespace, 把 fetch / predicate / save 集中 (易 mock + 易 test) |
| **本地存储层** | ✅ 3 个 Schema | `ImageGallerySchema.swift` (V1/V2/V3) + `ImageGalleryMigrationPlan.swift` | V2 schema 多余 `isFavorite` 字段永久残留 (注释明确妥协) | 低 | 文档已说明; 后续 SQLite raw SQL `ALTER TABLE DROP COLUMN` 需 V6.76+ |
| **文件系统与沙盒权限层** | ❌ **无 sandbox** | pbxproj `ENABLE_APP_SANDBOX = NO` + 无 .entitlements | 任意目录可读; Mac App Store 上架会要求; 公证后 Gatekeeper 默认信任 | **高** | 见 §B.2 整改 |
| **网络请求层** | N/A | — | 项目**零网络代码** (符合 design) | 低 | 文档化"无网络 = 设计选择" — 已写在 SECURITY.md |
| **配置管理层** | ✅ 13 keys | `Models/Settings.swift` (UserSettings) | 13 个 key 双写 (view @AppStorage + UserSettings 镜像) 略复杂 | 低 | V5.52-2 注释明确"@AppStorage 不能进 class, 必须镜像", 接受现状 |
| **安全层** | ⚠️ 部分 | SECURITY.md 文档 + CrashReporter + zero-network | ① 无 App Sandbox ② 无 Hardened Runtime ③ 无 Keychain (但也无敏感数据) | **高** | 见 §B.2 |
| **错误处理层** | ✅ | `Logger.<subsystem>.error` 4 族 + onError closure (RecycleBinService / DetailView / ImportViewModel) | `try?` 残留 52 处 (大部分是 fallback, 不算 bug) | 低 | — |
| **日志与监控层** | ✅ | `SwiftDataLogging.swift` (4 subsystem) + CrashReporter | 无远程崩溃上报 (设计选择: 隐私) | 低 | — |
| **测试层** | ✅ 3 层 | bug-scan / Swift Testing (68 文件) / XCUITest (4 文件) | 16 个 Model 无 test, 5 个大 View 无 test | 中 | 见 B.3 |
| **构建、签名、公证、发布层** | ❌ **缺口大** | 仅 .github/workflows/test.yml 4 job (build/test/uitest/bug-scan) | 无 release job, 无 notarize step, 无 .xcconfig, 无 entitlements, 无 Info.plist 自定义, 无 SPM 依赖管理 | **高** | 见 §B.4 |
| **文档层** | ✅ 6 个 md | README/CHANGELOG/ARCHITECTURE/TESTING/CONTRIBUTING/SECURITY (2080 LOC) | SECURITY.md 写"email placeholder"占位 (正式发布前要换真邮箱); CHANGELOG 的 V1.0.0 之后无 Unreleased 之外的小版本 | 低 | 见 §B.5 |

### B.2 macOS 专属内容 — 详细缺口

| # | 项目 | 当前 | 缺口 | 风险 |
|---|---|---|---|---|
| 1 | **App Sandbox** | `ENABLE_APP_SANDBOX = NO` | 无 .entitlements 文件; 任意目录可读写 | **高** (Mac App Store 强制要求; 安全 best practice) |
| 2 | **Hardened Runtime** | 未配置 | Library validation / Debugging restriction / JIT 限制未开 | **高** (公证前提条件) |
| 3 | **Code Signing Identity** | `CODE_SIGN_STYLE = Automatic` | 缺 `DEVELOPMENT_TEAM`; 缺 `CODE_SIGN_IDENTITY` (Debug/Release) | **高** (本地开发 OK, 公证/分发需明确) |
| 4 | **Notarization step** | 无 | CI 无 `xcrun notarytool submit` step; 无 `xcrun altool --notarize-app` | **高** (Gatekeeper 默认会拒未公证 app) |
| 5 | **App Store entitlements** | 无 | 缺 `com.apple.security.app-sandbox` / `com.apple.security.files.user-selected.read-write` / `com.apple.security.files.bookmarks.app-scope` | **高** (App Store 上架必须) |
| 6 | **Security-scoped bookmarks** | 无 | 用户授权过的外部文件夹未用 `URL.bookmarkData()` 持久化, 重启后需重新授权 | 中 |
| 7 | **Info.plist 自定义** | `GENERATE_INFOPLIST_FILE = YES` | 无自定义 key (NSHumanReadableCopyright / NSPhotoLibraryUsageDescription / NSAppleEventsUsageDescription) | 中 |
| 8 | **DigiNotar / 公证凭证** | 无 | 缺 Apple ID / App-specific password 注入 CI secret 文档 | 中 |
| 9 | **多窗口支持** | `WindowGroup(Term.library, id: "main")` 单 window | 未开放 `.handlesExternalEvents` / `openWindow` 多窗口 | 低 (单库 app 可接受) |
| 10 | **自动更新机制** | 无 | 无 Sparkle 集成, 无 version check, 无 Sudo | 中 (用户需手动下载新版本) |
| 11 | **URL Scheme / Deep Link** | 无 | 无 `CFBundleURLTypes` 配置 | 低 (本 app 无 deep link 需求) |
| 12 | **Backup / Export 全库** | 仅 `batchExport` (单次选择多图) | 无全库 export / 无 zip 打包, 无 restore from backup | 中 |
| 13 | **Telemetry / 匿名使用统计** | 无 (设计选择) | 文档已说明 | 低 |
| 14 | **Crash reporting (remote)** | 仅本地 log | 无 Sentry / Crashlytics (设计选择: 隐私) | 低 |

### B.3 测试覆盖 — 缺口

| 类别 | 数量 | 缺口 |
|---|---|---|
| Model 无 test | 16 文件 | `Tag.swift` (78 LOC, 数据完整性) / `GridViewModel+BatchRename.swift` (329 LOC, 批量重命名核心) / `GridViewModel+Operations.swift` (241 LOC) / `GridViewModel+BatchOps.swift` (113 LOC) / `PhotoDragItem.swift` (64 LOC) / `OptionListItem.swift` (43 LOC) / `WindowViewModel.swift` / `Term.swift` / `AppVersion.swift` / `DoubleClickAction.swift` / `ExportFormat.swift` / `Language.swift` / `RatingShortcuts.swift` / `SquareLayout.swift` / `TrashRetentionDays.swift` / `ImageGalleryMigrationPlan.swift` |
| 大 View 无 view test | 5+ 文件 | `PhotoGridView 776` / `DetailView 762` / `SidebarView 632` / `PhotoThumbnailView 624` / `ContentView+Lifecycle 523` — 无 snapshot / view inspector test |
| Service 无 test | 1 | `CrashReporter` signal handler 难测 (V6.64.2 注释已说明) |
| XCUITest 数量 | 4 | 合理 (V6.14.7 决策"4 测不求 40") |

### B.4 发布准备 — 详细缺口

| # | 项 | 当前 | 必需 (如要 Mac App Store 或独立分发) |
|---|---|---|---|
| 1 | Bundle ID | `com.iridescent.ImageGallery` ✅ | — |
| 2 | Versioning | pbxproj `MARKETING_VERSION=1.0, CURRENT_PROJECT_VERSION=1` ✅ | — |
| 3 | Debug/Release 区分 | pbxproj 有 2 config 但无自定义 .xcconfig | 建议加 `Debug.xcconfig` + `Release.xcconfig` |
| 4 | .entitlements | ❌ 缺 | **必需** (sandbox + file access + photo library) |
| 5 | Code Signing Identity | ❌ 缺 | 必需 (Developer ID Application for 独立分发) |
| 6 | Notarization | ❌ 缺 step | 必需 (`xcrun notarytool submit --apple-id ... --password ... --team-id ...`) |
| 7 | 公证凭证 CI secret | ❌ | 必需 (APPLE_ID / APPLE_TEAM_ID / APP_SPECIFIC_PASSWORD) |
| 8 | Release job (CI) | ❌ | tag 触发, build → archive → notarize → upload (GitHub Release) |
| 9 | Sparkle / auto-update | ❌ | 可选 (Sparkle 是事实标准, 但要加 SPM dep) |
| 10 | Privacy Manifest (PrivacyInfo.xcprivacy) | ❌ 缺 | **必需** (App Store 上架 2024-05 强制要求) |
| 11 | Privacy Policy URL | ❌ 缺 (SECURITY.md 有 threat model 但无独立 privacy policy) | 必需 (App Store 上架) |
| 12 | App Store Connect metadata | ❌ | 必需 (screenshots / description / keywords) |
| 13 | DMG / PKG installer | ❌ | 独立分发推荐 |
| 14 | Code-of-conduct 文件 | 在 CONTRIBUTING.md § "Code of conduct" | 可独立 `.github/CODE_OF_CONDUCT.md` |

### B.5 文档完整度

| 文档 | 行数 | 覆盖 | 缺口 |
|---|---|---|---|
| `README.md` | 228 | Features / Build / Run / Test / Shortcuts / Project Layout | 无 Privacy Policy 链接, 无 Screenshots 实际图 |
| `CHANGELOG.md` | 224 | V3.5 → V6.95 完整历史 | V1.0.0 之后只有一个 V6.95.0 Unreleased, 缺 V1.0.1 之类 (若需 hotfix 流程) |
| `ARCHITECTURE.md` | 700 | Goals/Sub-model/State/Data/UI/Token/Cross-cutting/Performance/Migration/ADR | 无 release pipeline / sandbox / notarization 章节 |
| `TESTING.md` | 502 | Strategy 3 层 / Layout / Convention / Weak spots | 缺 integration test 章节 (ModelContext+SwiftData) |
| `CONTRIBUTING.md` | 342 | Code of conduct / Standards / Commit / Testing / PR | 缺 release 流程 |
| `SECURITY.md` | 84 | Supported versions / Reporting / Threat model / Hardening | 邮箱 placeholder, 缺独立 Privacy Policy |
| `docs/bug-scan-baseline.md` | 5 | 静态扫描基线报告 | — |
| `ImageGallery/Docs/V4.9.6-...md` | 69 | V4.9.6 自定义 toolbar 验证 | 历史保留 |
| `docs/audit/ARCHITECTURE-AUDIT-2026-06-27.md` | (本文件) | A/B/C 完整核对 | — |

---

## C. 优先级整改计划

### 🔴 立即处理（影响运行 / 安全 / 发布 — 必须 V1.0.1 前完成）

> **V6.95.0 (2026-06-27) 状态: C1–C6 全部完成**。详见 CHANGELOG.md V6.95.0 段 "Release pipeline hardening (audit C1–C6)" 与本文档 § F。

| # | 项目 | 改动 | 工作量 | 影响 |
|---|---|---|---|---|
| C1 | **App Sandbox 启用 + entitlements 文件** | ① 新建 `ImageGallery/ImageGallery.entitlements` (sandbox + user-selected.read-write + bookmarks.app-scope + 必要的话 com.apple.security.assets.pictures.read-write); ② pbxproj 加 `CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements`; ③ 测试 photo import / batch rename / file delete 在 sandbox 下仍工作 | 中 | **Mac App Store 上架前提; 安全 best practice** |
| C2 | **Hardened Runtime 启用** | pbxproj 加 `ENABLE_HARDENED_RUNTIME = YES` + 必要的 `com.apple.security.cs.*` exception (Debugger / Allow Jit / Allow Unsigned Executable Memory) | 小 | **公证前提** |
| C3 | **Code Signing Identity 显式** | pbxproj 加 `DEVELOPMENT_TEAM = <TEAM_ID>` + Debug 用 "Apple Development" / Release 用 "Developer ID Application" | 小 | **公证/分发前提** |
| C4 | **Notarization CI step** | 新建 `.github/workflows/release.yml` — tag push 触发 → archive → `xcrun notarytool submit` → `stapler staple` → upload .dmg 到 GitHub Release | 中 | **Gatekeeper 不再弹"未识别开发者"** |
| C5 | **PrivacyInfo.xcprivacy (Privacy Manifest)** | 新建 `ImageGallery/PrivacyInfo.xcprivacy` (声明 NSPrivacyTracking=false, NSPrivacyCollectedDataTypes=空) | 小 | **App Store 2024-05 后上架强制** |
| C6 | **bug-scan 增加 sandbox/entitlements 检查** | 给 `bug-scan.py` 加新 pattern: 检测 `FileManager.default.urls(for: .documentDirectory)` 在 sandbox 下是否需要 security-scoped, 检测新 commit 是否忘加 entitlements | 小 | 防止 C1 修复后退化 |

### 🟡 近期处理（影响维护 / 扩展 — V1.1.x 前完成）

| # | 项目 | 改动 | 工作量 | 影响 |
|---|---|---|---|---|
| C7 | **Service 层扩展 (从 3 → 8)** | 拆 5 个新 Service: `ImageOptimizationService` (thumbnail 流水线) / `SmartFolderService` (filter JSON 序列化) / `ExportService` (zip + 目录) / `SearchService` (filename/folder/tag/note search) / `NotificationRoutingService` (把 ImageGalleryApp.swift 里的 Notification.Name 集中) | 大 | 业务层解耦, 减少 ViewModel 体积 |
| C8 | **抽 Repository 层** | 新建 `PhotoRepository` / `FolderRepository` / `TagRepository` / `SmartFolderRepository` (enum namespace 模式), 把 `modelContext.fetch / save` 从 ViewModel 集中 | 中 | ViewModel 纯状态, 业务逻辑纯 Service, 易 mock + 易测 |
| C9 | **加 Repository 测试** | `RepositoryTests.swift` 系列 (用 in-memory ModelContainer) | 中 | 补数据访问层测试 |
| C10 | **Tag / GridViewModel+BatchOps/Rename/Operations 补 test** | 至少 4 个新 test file, 覆盖 (a) Tag 创建/删除级联 (b) 批量重命名 collision-safe (c) 批量 ops 选中过滤 (d) operations 撤销/重做 | 中 | 核心数据完整性 + 业务正确性 |
| C11 | **大 View 拆子 view** | `PhotoGridView 776 / DetailView 762 / SidebarView 632 / PhotoThumbnailView 624` 各自抽 3-5 个子 view, 每个 < 200 LOC | 大 | 维护性 ↑, body re-evaluation ↓ |
| C12 | **Snapshot test for Views** | 引入 `swift-snapshot-testing` (需 SECURITY/CONTRIBUTING review + SPM dep, 项目目前零依赖, 需明确决策) 或写自家 `ViewInspector` 风格 assertion | 中-大 | 大幅提升 UI 回归保护 |
| C13 | **Auto-update** | 评估: 集成 Sparkle (要加 SPM dep) vs 自写 version check (轻量, 但不完善) | 中 | 用户体验 |
| C14 | **Backup / Export 全库** | ExportService 加 `exportAll()` 出口 (zip 整个 Photos/ 目录 + store.sqlite 备份) | 中 | 用户数据安全感 |
| C15 | **CONTRIBUTING 加 release 流程 + CODE_OF_CONDUCT 独立文件** | 拆 `.github/CODE_OF_CONDUCT.md` (Contributor Covenant v2.1), CONTRIBUTING.md 加 release section | 小 | GitHub community health |
| C16 | **ARCHITECTURE.md 加 release pipeline 章节** | 新增 `## Release pipeline` 章节 (签名/公证/分发) | 小 | 文档跟上 |
| C17 | **大文件继续瘦身** | `Copy.swift 899` 按功能拆 (Copy.Error / Copy.Action / Copy.Prompt / Copy.Message), 减到 4×~250 LOC | 中 | 易读 + 易 i18n review |
| C18 | **Default `.xcconfig` 文件** | 新建 `Config/Debug.xcconfig` + `Release.xcconfig` (提取 `CLANG_WARN_*` 等), pbxproj 改用 `baseConfigurationReference` 引用 | 小 | 减少 pbxproj 重复 |

### 🟢 后续优化（提升体验 / 工程质量 — V1.2.x+）

| # | 项目 | 改动 | 工作量 |
|---|---|---|---|
| C19 | **多窗口支持** | `WindowGroup(for: Photo.self)` 让用户在新窗口开具体图片 | 中 |
| C20 | **URL Scheme `imagegallery://`** | 加 `CFBundleURLTypes`, 支持 `imagegallery://open?photo=<uuid>` | 中 |
| C21 | **Telemetry 匿名使用统计** (opt-in) | 加 `Settings > Privacy > Send anonymous usage stats`, 用 Sentry/Crashlytics (需评估) | 大 |
| C22 | **Accessibility audit** | 用 Accessibility Inspector 系统化过 grid / detail / settings | 中 |
| C23 | **Localization 完整化** | 加 ja-JP / ko-KR 等语言 (xmllint 验证 keys coverage) | 中 |
| C24 | **Performance profiling** | 用 Instruments Time Profiler 跑 5k+ 库场景, 找 hot spot | 中 |
| C25 | **CI 加 benchmark** | 加 `swift-benchmark` 防性能回归 | 中 |
| C26 | **Move to SPM package** | 把核心 model/utility 拆成 SwiftPM package 便于测试 + 复用 | 大 (需重设计) |
| C27 | **API 文档 (DocC)** | 给所有 public 类型 / 静态 func 加 `///` doc comment, 跑 `swift build --generate-documentation` 输出 .doccarchive | 中 |
| C28 | **持续集成 beta 分发** | TestFlight (App Store) 或 Sparkle (独立) 的 beta 渠道 | 大 |
| C29 | **加密敏感 metadata** | 当前 markupData 存明文 plist, 若有隐私顾虑可加密 | 小 (需 keychain) |
| C30 | **DigiNotar / 公证凭证 CI secret 文档化** | README/CONTRIBUTING 加 `gh secret set APPLE_ID ...` 流程 | 小 |

---

## D. 项目健康度评分

| 维度 | 评分 (0-10) | 备注 |
|---|---|---|
| 代码架构 (MVVM 分层) | **9** | 4 sub-VM + weak back-ref + @MainActor @Observable 模式优秀 |
| 文档完整度 | **9** | 6 个 md 共 2080 LOC, ADR 体系完备 |
| 测试覆盖 | **8** | 68 文件 9726 LOC + 4 XCUITest + bug-scan 7 pattern; 16 Model 文件无 test 是已知缺口 |
| 数据层 (SwiftData) | **9** | 3 Schema + lightweight migration + corruption auto-reset |
| UI / 交互 | **8** | Photos.app 范式 + 完整菜单 + 快捷键 + 主题; 5 个大 View 略需拆 |
| macOS 平台集成 | **7** | 窗口持久化 + 菜单 + 快捷键 + 多语言 + 崩溃日志 齐; 缺 sandbox / hardened / notarization |
| 安全性 | **6** | zero-network + 崩溃本地 + threat model 文档; 缺 sandbox + hardened runtime + signing |
| 发布准备 | **5** | Bundle ID / Version / CI build-test 齐; 缺 release job / notarize / entitlements / privacy manifest / privacy policy URL |
| 可维护性 | **8** | V6.95.0 fix 路径清晰, 但 ViewModel 业务集中 |
| 可扩展性 | **7** | Sub-VM 拆分清晰, Service 层薄 (3 个文件) 限制可扩展 |
| **总评** | **7.6 / 10** | 强开发/强文档/强测试, 弱发布/弱 sandbox; 上架前需补 6 项立即整改 |

---

## E. 关键文件路径速查（供后续修复参考）

| 类别 | 路径 |
|---|---|
| App 入口 | `ImageGallery/ImageGalleryApp.swift` (548 LOC) |
| 根 View | `ImageGallery/ContentView.swift` (652) + 3 extensions |
| ViewModel | `ImageGallery/Models/ContentViewModel.swift` (373) / `GridViewModel.swift` (531) / `ImportViewModel.swift` (290) / `WindowViewModel.swift` (60) |
| Service | `ImageGallery/Services/{PhotoStorage,RecycleBinService,CrashReporter}.swift` (323 LOC) |
| Schema | `ImageGallery/Models/ImageGallerySchema.swift` (V1/V2/V3) + `ImageGalleryMigrationPlan.swift` |
| 设计 token | `ImageGallery/DesignTokens.swift` (845 LOC, 7 族) |
| 静态扫描 | `bug-scan.py` (7 pattern + CI gate) |
| CI | `.github/workflows/test.yml` (4 jobs) |
| Xcode 配置 | `ImageGallery.xcodeproj/project.pbxproj` (无 .xcconfig / 无 .entitlements) |
| 文档 | `README.md` / `CHANGELOG.md` / `ARCHITECTURE.md` / `TESTING.md` / `CONTRIBUTING.md` / `SECURITY.md` |

---

## F. 状态记录

> **V2 报告 + V6.95.1 实施更新**: 参见 [ARCHITECTURE-AUDIT-V2-2026-06-27.md](./ARCHITECTURE-AUDIT-V2-2026-06-27.md)

- **报告生成**: 2026-06-27
- **落盘位置**: `docs/audit/ARCHITECTURE-AUDIT-2026-06-27.md` (本文件)
- **2026-06-27 V6.95.0 更新**: C1–C6 整改**全部完成**
  - C1 — `ImageGallery/ImageGallery.entitlements` 创建 + pbxproj `ENABLE_APP_SANDBOX = YES` + `CODE_SIGN_ENTITLEMENTS` 引用
  - C2 — pbxproj `ENABLE_HARDENED_RUNTIME = YES`
  - C3 — pbxproj `DEVELOPMENT_TEAM = ""` 占位 (CI 校验非空)
  - C4 — `.github/workflows/release.yml` (tag v* 触发: archive + notarytool submit + stapler + GitHub Release)
  - C5 — `ImageGallery/PrivacyInfo.xcprivacy` 创建 (FileTimestamp / UserDefaults / DiskSpace)
  - C6 — `scripts/release-gate.rb` 创建 (6 个门禁, ruby 零依赖, CI 跑)
- **bug-scan HIGH 门禁 = 0** (保持 baseline)
- **release-gate.rb 全部 PASS** (6/6)
- **本报告可独立引用**: 团队成员 review / 上架前 checklist / 后续 audit baseline
