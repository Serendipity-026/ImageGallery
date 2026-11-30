# 多媒体改造收口执行地图（2026-11-30）

> 定位：只读分析 + 执行手册，不修改任何生产代码。生成时间 2026-11-30 20:15（Asia/Shanghai），数据源为 git status / git diff --numstat 实时快照。
> 上游问题清单：docs/audit/MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md；本文回答“切成哪些提交、按什么顺序、每步怎么验”。
> **执行记录（2026-11-30 21:35）**：检查点已按方案 A 提交 `98746172`（219 文件，+7,261/−2,353），下文 221 路径为提交前基线；后续以 F1–F5 修复批次推进，证据见 docs/evidence/closure-checkpoint-2026-11-30.md。

## 0. 结论（TL;DR）

1. 未提交共 **221 个路径**（192 修改 / 28 已暂存新增 / 1 删除），**+7,279 / −2,353 行**。
2. 按主题切 7–8 个提交**不可行**：这次改造是编译原子的。HEAD 上有 **34 个 Swift 文件**引用 isFavorite，而工作树把该字段从 Photo 与 V1–V7 快照中删除；另有 8 个大文件同时承载“删收藏 + 媒体类型 + UI 打磨”三条线。任何主题切片都会让中间提交编不过或测试跑不起来。
3. 推荐收口 = **3 个提交**：P0 工具（1 文件，现在可做）→ U2 代码原子提交（213 文件）→ U3 文档（7 文件）。之后用独立小提交把门禁转绿，再推送、打 tag。
4. **现在能零冲突推进的只有 P0**（本文 + 我负责的脚本改动）。代码提交必须等改造方停笔（见第 7 节风险 1）。

## 1. 现场快照（2026-11-30 20:10 左右）

- HEAD **f63df929**（本轮已提交：7744c0f3 文档归档、53233ae3 公证 Runbook、f63df929 Runbook 脱敏）。
- 工作树：192 M / 28 A（已暂存，+2,399 行）/ 1 D；没有 untracked 文件（全部已暂存）。
- 28 个 A 的归属：扩展 9、schema/迁移 6、媒体 10、UI 2（SettingsSidebar、PhotoColorLabelUITest）、构建配置 1（ImageGalleryInfo.plist）。
- **改造仍在活动**：ImageGallery/UI/Components/ToolbarIconStyle.swift 于 20:08:22 被写入、PhotosMainWindowView.swift 于 20:04:46 被写入。收口动作必须在这之后确认停笔。
- 未跟踪文件的路径全部已进索引，因此 `git status` 不再显示 `??`；不要误以为工作树已干净。
- 构建配置成对变更：ImageGallery.xcodeproj/project.pbxproj 两处把 `INFOPLIST_KEY_CFBundleURLTypes` 换成 `INFOPLIST_FILE = ImageGalleryInfo.plist`，而该 plist 是未跟踪的 A 文件。

### 1.1 门禁现状

| 门禁 | 命令 | 现状 | 收口目标 |
|---|---|---|---|
| 编译 | xcodebuild ... build-for-testing | 19:2x 曾 SUCCEEDED；此后树仍有写入，需重跑 | SUCCEEDED |
| 单元测试 | script -q /dev/null xcodebuild ... test-without-building -only-testing:ImageGalleryTests | 1156 tests / 135 suites，5 issues（2 个断言滞后于改造） | 0 issue |
| UI 测试 | xcodebuild test -only-testing:ImageGalleryUITests | 无 TTY 环境未执行；最近一次文档记录 53/57 | 全过（需真实终端） |
| 静态分析 | python3 scripts/run-static-analysis.py | **PASS**（i18n 0 缺失、docs-links 91 链接全过） | PASS |
| 发布门禁 | ruby scripts/release-gate.rb | **2 failures**（C6 ×2） | 0 |
| 脚本契约 | python3 -m unittest discover -s scripts/tests -p "test_*.py" | **116 tests / 7 failures**（全部是契约测试滞后于改造） | 0 |
| 扩展 DOM | node scripts/tests/picker_dom_test.mjs / web_extension_i18n_test.mjs / safari_popup_test.mjs | 29 / 11 / 全过 | 全过且接入 CI |
| 链接 | python3 scripts/check-docs-links.py --quiet | 91 links all resolve | 全过 |
| 发布预检 | ./scripts/release-preflight.sh | 1 FAIL：本机无 Developer ID 证书 | 0 FAIL（需用户凭据） |

7 个 Python 契约失败（均为改造方代码与 HEAD 期契约的落差，不属本次新增缺陷）：

1. test_background_reports_rejection_and_failure_counts（background.js 报告文案）
2. test_current_schema_is_the_live_model_owner（V5 声明位置变化）
3. test_library_selection_cluster_is_always_mounted（选择簇挂载）
4. test_library_toolbar_exposes_document_actions（工具栏文档动作）
5. test_production_text_uses_typography_tokens（字号 token）
6. test_settings_spacing_uses_design_tokens（设置页间距 token）
7. test_settings_views_use_typography_tokens_only（设置页字号 token）

## 2. 为什么不能按主题拆提交

| 耦合 | 证据 | 后果 |
|---|---|---|
| isFavorite 编译绑定 | HEAD 上 `git grep -l isFavorite HEAD -- "*.swift"` = 34 个文件（App/StartupMaintenanceService、Domain/Models/Photo、PhotoDetailView、PhotosMainWindowView、ViewerToolbar 等）；改造删除该字段并删除 PhotoIsFavoriteComputedTests.swift | 只提交 schema 层 → 其余 34 个 HEAD 文件引用不存在的成员，编不过 |
| 单文件多主题 | PhotosMainWindowView.swift 255/52、PhotosMainContentView.swift 161/120、PhotoListView.swift 146/28、PhotosSidebar.swift 187/42、PhotoInfoInspectorView.swift 138/39、NativePhotoCollectionItem.swift 167/18、PhotoViewerSharedTransition.swift 115/71、ZoomablePhotoView.swift 88/11 | 按主题切必须在同一文件内拆 hunk，pathspec 做不到，partial staging 易错 |
| i18n 单一文件 | Localizable.xcstrings +589/−518（改造）+ 我补的 12 键 × 3 语 | 文案无法按功能切分 |
| 扩展双侧同步 | Chrome/Safari 的 popup.css/html/js、scanner.js、picker.css/js、background.js 8 个文件逐字节相同（仅 manifest.json 不同）；sync-browser-extensions.sh 的 SHARED_FILES 已扩到 7 个；popup.js 用 scripting.executeScript 加载 scanner.js | 分开提交会造成两侧不一致、parity 失败 |
| 扩展测试依赖主程序 | test_browser_extension_contracts.py 断言 ImageImporter.swift 内新增的 guard self.isCurrentImportOperation(operationID) 文案 | 只提交扩展 → 断言对着 HEAD 旧代码，红 |
| 构建配置成对 | pbxproj ↔ ImageGalleryInfo.plist | 只提交其一 → 构建失败或 URL scheme 丢失 |

结论：把这次改造当成**一个功能单元**提交，是本仓库当前成本最低、可回滚性最好的做法；拆细只在“提交后逐批人工 build 验证”时才成立，见 3.1 方案 B。

## 3. 推荐提交单元与顺序

### 3.1 方案 A（推荐）：1 个代码提交 + 2 个零风险提交

| 批次 | 时机 | 路径数 | 行数 | 内容 | 验证 |
|---|---|---|---|---|---|
| C0 工具 | 现在 | 1 | +10 | scripts/run-static-analysis.py 增加 docs-links gate | static analysis PASS |
| C0 本文 | 现在 | 1 | 新增 | 本执行地图 | docs contract + 链接检查 |
| C0 schema 决策（可选） | 现在 | 1 | +36 | docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md（已暂存 A） | docs contract |
| U2 代码原子提交 | 改造停笔后 | 213 | +7,209/−2,335 | schema 19 + 媒体 26 + 查看器/网格 30 + 外壳/侧栏/工具栏/设置 97 + 扩展 34 + UI 测试 7 | 全量 build + 单测 + 静态分析 + 扩展 DOM |
| U3 文档 | U2 之后 | 7 | +60/−18 | docs/README、docs/ROADMAP、SWIFTDATA_SCHEMA_MIGRATION_POLICY、configuration、features、BrowserExtensions/README | docs contract + 链接检查 |

U2 必须包含 28 个已暂存 A 文件、Localizable.xcstrings、pbxproj + Info.plist。提交信息建议：

```
Consolidate multimedia library refactor (schema V8, media types, viewer/grid/UI)

- Schema V8 adds Folder.parentID; V1-V7 frozen snapshots; favorite field removed
- LibraryMediaKind drives import, sidebar, stats, viewer filtering
- Browser extension popup/scanner + Chrome/Safari parity
- Localization catalog updated for all new keys
- 28 previously-untracked build-required files added

Gates: build/test suite pending; see docs/audit/MULTIMEDIA-REFACTOR-CLOSURE-CHECKLIST-2026-11-30.md
```

提交方式（避免把不想提交的东西带进去）：

```bash
git add <显式路径列表>
git commit -F /tmp/ig-closure-code-msg.txt -- <同样的显式路径列表>
```

不要使用 `git add -A`、`git commit -a`；不要 `git checkout -- .` / `git reset --hard` / `git clean -fd`（会丢改造工作树）。

### 3.2 方案 B（不推荐）：按主题拆 6–7 个提交

若必须拆，唯一顺序是：i18n catalog → schema/模型 → 媒体核心与导入 → 查看器/网格 → 外壳/侧栏/工具栏/设置 → 扩展 → UI 测试 → 文档。除文档与 i18n 外，前 5 个提交单独 checkout 都会编译失败（isFavorite 绑定与跨文件 API 迁移），扩展提交的契约测试也依赖主程序文案。代价：额外 2–3 小时逐批 build，且历史里留下 4 个红灯提交，不利于 bisect。若仍要拆，建议先把整棵工作树提交为一个 WIP 提交，再在新分支上用 `git reset --soft` 逐批重切，**且只保留每批都验证过 build 的切法**；验证不过就 squash 回去。

## 4. 配套修复（U2 之后，按主题独立小提交，每批都可构建）

| 批次 | 内容 | 关键位置 | 验证 |
|---|---|---|---|
| F1 门禁修复 | 拆两处 .task 闭包；更新 2 个滞后断言 | AlbumOverviewView.swift:595（12 statements）、PhotoListView.swift:322（13 statements）；ContentViewModelStateTests.swift:191、Phase6PresentationPolicyTests.swift:10-13 | release-gate 0、单测 0 issue |
| F2 契约更新 | 7 个 Python 契约失败逐项归因更新（见 1.1 列表） | scripts/tests/*.py | discover 116/0 |
| F3 媒体 P1 | 重新定位原片按类型分派；0×0 不参与形状筛选/不进查看器（查看器已修）；视频缩略图负缓存；扩展名与实际类型一致；混合旋转不把非图片计失败 | ContentViewModel+FileRelinking.swift:35-48、PhotoStats+Filter.swift:101-104、VideoThumbnailGenerator.swift:31、ImageImporter+Import.swift:130-136 | 对应单测 + build |
| F4 schema 简化 | 删 V1→V7 死迁移段；currentSchemaVersion 7.0.0→8.0.0 并补 readableBackupSchemaVersions；迁移测试改“当前基线建库→重开”；重写 policy；ARCHITECTURE:114 校正 | ImageGalleryMigrationPlan.swift:44-50、ImageGalleryLibraryFormat.swift:5/10/11、ImageGallerySchemaTests.swift:101-105 | build + migration tests + docs contract |
| F5 CI 接线 | 新增 node 扩展测试 job（picker/i18n/safari popup）；Linux static-analysis 已有 macOS-only skip | .github/workflows/test.yml、scripts/tests/*.mjs | CI 绿 |

## 5. 同一提交硬约束（不可拆清单）

| 组 | 必须同提交的路径 | 原因 |
|---|---|---|
| schema | ImageGallerySchema.swift、ImageGallerySchemaV4.swift、V5/V6/V7 新快照、ImageGalleryMigrationPlan.swift、ImageGallerySchemaTests.swift、PhotoColorLabelMigrationTests.swift、ProjectHierarchyMigrationTests.swift、PhotoIsFavoriteComputedTests.swift（删除）、Photo.swift、Folder.swift、StartupMaintenanceService.swift、AppDelegate+Lifecycle.swift、ImageGalleryLibraryFormat.swift、ImageGalleryStartupCoordinator.swift、DomainModelTests.swift、LargeLibraryFixture.swift | 删字段 + 快照重写 + 调用方删除必须同时生效，否则编译或迁移测试自洽性被破坏 |
| i18n | Localizable.xcstrings + 所有引用新 key 的 Swift（Copy/*、Shell、Settings、媒体、扩展） | 缺值 static analysis 红；删旧 key 与视图改造绑定 |
| 扩展 | Chrome/Safari 8 个共享文件、manifest.json ×2、sync/package/install 脚本、Features/BrowserExtension/*、SafariWebExtensionHandler.swift、浏览器测试、scripts/tests/*.mjs、AppDelegate+URLScheme.swift、Info.plist、pbxproj | 双侧必须逐字节一致；popup 依赖 scanner；URL scheme 注册靠 pbxproj+plist |
| 测试 | 每个 ImageGalleryTests / ImageGalleryUITests 文件与其被测生产代码 | 测试编译依赖新 API；分开提交必红 |
| 28 个 A | 全部 28 个已暂存文件 | 构建必需（V5–V7、LibraryMediaKind、MediaFileValidator、VideoThumbnailGenerator、ExternalMediaOpener、tiny-video.mp4、扩展资源等），缺一个编译或测试失败 |

## 6. 执行前仪式与回滚

1. 备份未提交工作（不打扰工作树）：`git diff HEAD > /tmp/pre-closure.patch`、`git diff --cached > /tmp/pre-closure-staged.patch`，并记下 HEAD。
2. 停笔确认：`find . -newermt "-10 minutes" -type f | grep -v DerivedData` 输出为空；改造方明确回复已停。
3. 每轮构建用全新 DerivedData + `OTHER_SWIFT_FLAGS="-disable-sandbox"`；构建后 `scripts/clean-build-caches.sh --apply` 清理约 500MB。
4. 回滚单个提交：`git reset --soft HEAD~1`（保留内容）；不要 `git reset --hard`。
5. 门禁未全绿前不推送：CI 只在推送时构建，红提交会消耗 Actions 分钟并污染远端历史。

## 7. 风险清单

| # | 风险 | 说明 | 缓解 |
|---|---|---|---|
| 1 | 改造仍在写入 | 20:08:22 ToolbarIconStyle.swift、20:04:46 PhotosMainWindowView.swift 刚被修改 | 只做 pathspec 限定的 P0；U2 前要求停笔并复检 mtime |
| 2 | 单提交体积大（213 文件 +7.2k） | review 困难、二分定位差 | 提交信息列范围与已知门禁状态；收口报告记录验证命令与结果 |
| 3 | Info.plist 与 GENERATE_INFOPLIST_FILE=YES 并存 | 合并生成可能丢掉 CFBundleURLTypes | 构建后 `plutil -p <App>/Contents/Info.plist | grep -A3 CFBundleURLTypes` 验证 imagegallery scheme |
| 4 | Localizable 两人同时改 | 改造 +589/−518 与我的 36 值在同一文件 | U2 前 `run-static-analysis.py` 兜底 0 缺失；diff 确认无回退 |
| 5 | 推送风险 | 分支无 upstream、1056 提交未推送、origin/master 停在 db9bff7 | 先推分支（不 force），保留远端 master 不动；tag 只在全绿后打 |
| 6 | 本机无 Developer ID | preflight 1 FAIL | 用户侧入会 + 证书；内部测试版可先 ad-hoc |

## 8. 需要拍板

1. 冻结点：改造方何时停笔？（决定 U2 时间）
2. 接受方案 A 的单提交，还是要求方案 B 拆细（多 2–3 小时 + 4 个红灯中间提交）？
3. 推送策略：直接推 codex/worktree-consolidated-2026-07-20，还是先开 PR 到 master？（1056 提交未推送）
4. 是否现在就提交 C0 schema 决策文档（把 28 个 A 减到 27）？

## 附录 A 文件归属（221 路径，按提交单元）

> 由 git status 与 diff --numstat 生成；第一列为路径，括号内为状态与 +/− 行数。A 文件的行数为暂存内容相对 HEAD 新增。

### schema（19）

- `ImageGallery/App/AppDelegate+Lifecycle.swift` (M, +3/-4)
- `ImageGallery/App/ImageGalleryStartupCoordinator.swift` (M, +9/-3)
- `ImageGallery/App/StartupMaintenanceService.swift` (M, +0/-14)
- `ImageGallery/Core/Constants/ImageGalleryLibraryFormat.swift` (M, +5/-3)
- `ImageGallery/Core/Constants/UserDefaultsKeys.swift` (M, +0/-2)
- `ImageGallery/Core/Performance/LargeLibraryFixture.swift` (M, +1/-8)
- `ImageGallery/Domain/Models/Folder.swift` (M, +1/-0)
- `ImageGallery/Domain/Models/Photo.swift` (M, +9/-8)
- `ImageGallery/UI/Models/ImageGalleryMigrationPlan.swift` (M, +11/-2)
- `ImageGallery/UI/Models/ImageGallerySchema.swift` (M, +40/-30)
- `ImageGallery/UI/Models/ImageGallerySchemaV4.swift` (M, +0/-1)
- `ImageGallery/UI/Models/ImageGallerySchemaV5.swift` (A, +180/-0)
- `ImageGallery/UI/Models/ImageGallerySchemaV6.swift` (A, +181/-0)
- `ImageGallery/UI/Models/ImageGallerySchemaV7.swift` (A, +183/-0)
- `ImageGalleryTests/DomainModelTests.swift` (M, +0/-17)
- `ImageGalleryTests/ImageGallerySchemaTests.swift` (M, +15/-9)
- `ImageGalleryTests/PhotoColorLabelMigrationTests.swift` (A, +85/-0)
- `ImageGalleryTests/PhotoIsFavoriteComputedTests.swift` (D, +0/-85)
- `ImageGalleryTests/ProjectHierarchyMigrationTests.swift` (A, +41/-0)

### media（26）

- `ImageGallery/Core/Cache/VideoThumbnailGenerator.swift` (A, +38/-0)
- `ImageGallery/Domain/Models/LibraryMediaKind.swift` (A, +45/-0)
- `ImageGallery/Features/Import/Core/ImageContentValidator.swift` (M, +9/-8)
- `ImageGallery/Features/Import/Core/ImageImporter.swift` (M, +4/-1)
- `ImageGallery/Features/Import/Core/ImageImporter+Import.swift` (M, +20/-11)
- `ImageGallery/Features/Import/Core/ImageImporter+Types.swift` (M, +6/-2)
- `ImageGallery/Features/Import/Core/MediaFileValidator.swift` (A, +98/-0)
- `ImageGallery/Features/Import/Web/WebImageDownloadService.swift` (M, +22/-0)
- `ImageGallery/Features/Import/Web/WebImageImportRequest.swift` (M, +16/-0)
- `ImageGallery/Presentation/ViewModels/Import/ImportSessionState.swift` (M, +15/-1)
- `ImageGallery/Presentation/ViewModels/Import/ImportViewModel.swift` (M, +2/-0)
- `ImageGallery/Presentation/ViewModels/Import/ImportViewModel+Core.swift` (M, +79/-25)
- `ImageGallery/Presentation/ViewModels/Import/ImportViewModel+Drop.swift` (M, +4/-7)
- `ImageGallery/Presentation/ViewModels/Import/ImportViewModel+Execution.swift` (M, +15/-20)
- `ImageGallery/Services/ExternalMediaOpener.swift` (A, +20/-0)
- `ImageGallery/UI/Models/Copy/Copy+ImportLocation.swift` (M, +1/-1)
- `ImageGalleryTests/ExternalMediaOpenerTests.swift` (A, +34/-0)
- `ImageGalleryTests/Fixtures/tiny-video.mp4` (A, +0/-0)
- `ImageGalleryTests/ImageContentValidatorTests.swift` (M, +4/-4)
- `ImageGalleryTests/ImageImporterMetadataTests.swift` (M, +20/-0)
- `ImageGalleryTests/LibraryMediaKindTests.swift` (A, +36/-0)
- `ImageGalleryTests/MediaFileValidatorTests.swift` (A, +61/-0)
- `ImageGalleryTests/MediaImportTests.swift` (A, +68/-0)
- `ImageGalleryTests/VideoThumbnailGeneratorTests.swift` (A, +16/-0)
- `ImageGalleryTests/WebImageImportRequestTests.swift` (M, +73/-0)
- `ImageGalleryTests/WebImageImportURLTests.swift` (M, +39/-0)

### viewer-grid（30）

- `ImageGallery/Core/Cache/DiskThumbnailCache.swift` (M, +4/-1)
- `ImageGallery/Core/Cache/ImageLoader.swift` (M, +3/-4)
- `ImageGallery/Core/Cache/ThumbnailCache.swift` (M, +13/-0)
- `ImageGallery/Domain/Stats/PhotoStats+Filter.swift` (M, +1/-6)
- `ImageGallery/Domain/Stats/PhotoStats+Grouping.swift` (M, +1/-7)
- `ImageGallery/Domain/Stats/PhotoStatsSnapshot.swift` (M, +11/-4)
- `ImageGallery/Features/PhotoViewer/Views/BatchPhotoInfoInspectorView.swift` (M, +15/-4)
- `ImageGallery/Features/PhotoViewer/Views/ImmersivePhotoStackWrapper.swift` (M, +8/-4)
- `ImageGallery/Features/PhotoViewer/Views/PhotoDetailCommandTokens.swift` (M, +0/-1)
- `ImageGallery/Features/PhotoViewer/Views/PhotoDetailKeyboardHandler.swift` (M, +0/-8)
- `ImageGallery/Features/PhotoViewer/Views/PhotoDetailView.swift` (M, +8/-27)
- `ImageGallery/Features/PhotoViewer/Views/PhotoDetailViewModel.swift` (M, +4/-4)
- `ImageGallery/Features/PhotoViewer/Views/PhotoInfoInspectorView.swift` (M, +138/-39)
- `ImageGallery/Features/PhotoViewer/Views/PhotoViewerSharedTransition.swift` (M, +115/-71)
- `ImageGallery/Features/PhotoViewer/Views/ZoomablePhotoView.swift` (M, +88/-11)
- `ImageGallery/Presentation/State/FilterState.swift` (M, +5/-13)
- `ImageGallery/Presentation/State/SidebarSelection.swift` (M, +2/-2)
- `ImageGallery/Presentation/ViewModels/Content/ContentViewModel+Selection.swift` (M, +4/-2)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift` (M, +167/-18)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+ContextMenu.swift` (M, +36/-18)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItemSupport.swift` (M, +52/-9)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoContextMenuActions.swift` (M, +23/-8)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoGridLayout.swift` (M, +38/-11)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotosCollectionGrid.swift` (M, +25/-8)
- `ImageGallery/UI/Components/FilterPanelView.swift` (M, +6/-23)
- `ImageGallery/UI/Models/Copy/Copy+GridAlert.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+GridEmpty.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+Panel.swift` (M, +0/-1)
- `ImageGalleryTests/FilterStateTests.swift` (M, +6/-12)
- `ImageGalleryTests/SidebarSelectionTests.swift` (M, +3/-8)

### shell-ui（97）

- `ImageGallery/App/AppRuntimeEnvironment.swift` (M, +17/-0)
- `ImageGallery/App/ImageGalleryApp.swift` (M, +1/-1)
- `ImageGallery/App/ImageGalleryApp+Body.swift` (M, +30/-8)
- `ImageGallery/App/ImageGalleryApp+MenuCommands.swift` (M, +0/-17)
- `ImageGallery/Core/Undo/ImageGalleryUndoManager.swift` (M, +0/-1)
- `ImageGallery/Localizable.xcstrings` (M, +589/-518)
- `ImageGallery/Presentation/ViewModels/Content/ContentViewModel+Folder.swift` (M, +24/-0)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel.swift` (M, +5/-1)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Navigation.swift` (M, +1/-1)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Operations.swift` (M, +14/-4)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Rating.swift` (M, +15/-20)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Rename.swift` (M, +15/-0)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Sidebar.swift` (M, +0/-5)
- `ImageGallery/Presentation/ViewModels/Grid/GridViewModel+Visible.swift` (M, +8/-5)
- `ImageGallery/Presentation/ViewModels/Settings/Settings.swift` (M, +0/-8)
- `ImageGallery/Presentation/ViewModels/Settings/Settings+Reset.swift` (M, +0/-1)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/AlbumOverviewView.swift` (M, +37/-14)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/DuplicateReviewView.swift` (M, +12/-13)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ImportSessionBanner.swift` (M, +1/-181)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/LibraryEmptyStatePresentation.swift` (M, +1/-8)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift` (M, +146/-28)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotoContextMenu.swift` (M, +34/-27)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContentView.swift` (M, +161/-120)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainSplitView.swift` (M, +46/-5)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift` (M, +255/-52)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/TagOverviewView.swift` (M, +13/-13)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Sidebar/PhotosSidebar.swift` (M, +187/-42)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/LibraryToolbar.swift` (M, +2/-8)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbar.swift` (M, +65/-51)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbarActions.swift` (M, +0/-4)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbarFilterControl.swift` (M, +0/-12)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbarSelectionControls.swift` (M, +5/-32)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbarZoomControls.swift` (M, +5/-0)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/RecycleBinToolbar.swift` (M, +3/-3)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/RecycleBinViewerToolbar.swift` (M, +2/-2)
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/ViewerToolbar.swift` (M, +2/-17)
- `ImageGallery/Scenes/MainWindow/Root/Actions/ContentView+MainWindowBodyActions.swift` (M, +1/-1)
- `ImageGallery/Scenes/MainWindow/Root/Actions/MainWindowFocusedActions.swift` (M, +0/-3)
- `ImageGallery/Scenes/MainWindow/Root/Actions/MainWindowFocusedActions+Factory.swift` (M, +0/-13)
- `ImageGallery/Scenes/MainWindow/Root/Actions/MainWindowInputActions.swift` (M, +8/-3)
- `ImageGallery/Scenes/MainWindow/Root/ContentView+BodyContent.swift` (M, +2/-0)
- `ImageGallery/Scenes/Settings/Views/BrowserExtensionInstallSheet.swift` (M, +35/-1)
- `ImageGallery/Scenes/Settings/Views/SettingsSidebar.swift` (A, +66/-0)
- `ImageGallery/Scenes/Settings/Views/SettingsView.swift` (M, +15/-1)
- `ImageGallery/Scenes/Settings/Views/SettingsView+Body.swift` (M, +28/-35)
- `ImageGallery/Scenes/Settings/Views/SettingsView+Browser.swift` (M, +13/-6)
- `ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift` (M, +57/-31)
- `ImageGallery/Scenes/Settings/Views/SettingsView+General.swift` (M, +7/-7)
- `ImageGallery/Scenes/Settings/Views/SettingsView+Library.swift` (M, +7/-7)
- `ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift` (M, +9/-20)
- `ImageGallery/Services/LibraryBackupPreferences.swift` (M, +0/-1)
- `ImageGallery/Services/LibraryMutationPublication.swift` (M, +1/-3)
- `ImageGallery/Services/PhotoRotationCoordinator.swift` (M, +2/-1)
- `ImageGallery/UI/Components/FileSizeFormatter.swift` (M, +3/-2)
- `ImageGallery/UI/Components/ToolbarIconStyle.swift` (M, +234/-14)
- `ImageGallery/UI/DesignTokens/Animation.swift` (M, +4/-0)
- `ImageGallery/UI/DesignTokens/Base+Surface.swift` (M, +0/-2)
- `ImageGallery/UI/DesignTokens/IconNames.swift` (M, +1/-1)
- `ImageGallery/UI/DesignTokens/Typography.swift` (M, +1/-1)
- `ImageGallery/UI/Models/AppError+GalleryError.swift` (M, +7/-1)
- `ImageGallery/UI/Models/AppError+Operations.swift` (M, +1/-1)
- `ImageGallery/UI/Models/BatchRenameTemplate.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+Accessibility.swift` (M, +1/-6)
- `ImageGallery/UI/Models/Copy/Copy+Action.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+AlbumOverview.swift` (M, +11/-11)
- `ImageGallery/UI/Models/Copy/Copy+Batch.swift` (M, +15/-11)
- `ImageGallery/UI/Models/Copy/Copy+BrowserExtension.swift` (M, +2/-2)
- `ImageGallery/UI/Models/Copy/Copy+BrowserExtensionInstall.swift` (M, +2/-2)
- `ImageGallery/UI/Models/Copy/Copy+ContextMenu.swift` (M, +1/-6)
- `ImageGallery/UI/Models/Copy/Copy+DuplicatesReview.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+EmptyState.swift` (M, +3/-5)
- `ImageGallery/UI/Models/Copy/Copy+LibraryHealth.swift` (M, +2/-2)
- `ImageGallery/UI/Models/Copy/Copy+Menu.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+SettingsPage.swift` (M, +3/-5)
- `ImageGallery/UI/Models/Copy/Copy+Sidebar.swift` (M, +12/-13)
- `ImageGallery/UI/Models/Copy/Copy+SidebarText.swift` (M, +1/-1)
- `ImageGallery/UI/Models/Copy/Copy+Storage.swift` (M, +1/-1)
- `ImageGalleryTests/AppRuntimeEnvironmentTests.swift` (M, +12/-0)
- `ImageGalleryTests/ContentViewModelBatchTests.swift` (M, +68/-0)
- `ImageGalleryTests/ContentViewModelImportTests.swift` (M, +189/-0)
- `ImageGalleryTests/CopyNewKeyTests.swift` (M, +0/-16)
- `ImageGalleryTests/FileSizeFormatterTests.swift` (M, +7/-8)
- `ImageGalleryTests/ImageLoaderTests.swift` (M, +13/-0)
- `ImageGalleryTests/LargeLibraryFixtureTests.swift` (M, +0/-3)
- `ImageGalleryTests/LibraryBackupServiceTests.swift` (M, +2/-2)
- `ImageGalleryTests/NativePhotoCellAccessibilityTests.swift` (M, +23/-4)
- `ImageGalleryTests/NativePhotoContextMenuTests.swift` (M, +39/-15)
- `ImageGalleryTests/NativePhotoGridColumnPolicyTests.swift` (M, +36/-0)
- `ImageGalleryTests/NativePhotoGridInteractionPolicyTests.swift` (M, +9/-4)
- `ImageGalleryTests/Phase2InfrastructureTests.swift` (M, +2/-0)
- `ImageGalleryTests/PhotoInfoInspectorPresentationTests.swift` (M, +6/-0)
- `ImageGalleryTests/PhotoStatsFilterTests.swift` (M, +0/-33)
- `ImageGalleryTests/PhotoStatsSnapshotTests.swift` (M, +12/-13)
- `ImageGalleryTests/PhotoViewerSharedTransitionGeometryTests.swift` (M, +35/-11)
- `ImageGalleryTests/UserSettingsTests.swift` (M, +1/-1)
- `ImageGalleryTests/ViewerToolbarActionsTests.swift` (M, +1/-7)
- `ImageGalleryTests/WorkspaceSubtitlePolicyTests.swift` (M, +1/-1)

### extension（34）

- `BrowserExtensions/Chrome/background.js` (M, +17/-6)
- `BrowserExtensions/Chrome/manifest.json` (M, +9/-3)
- `BrowserExtensions/Chrome/picker.css` (M, +75/-17)
- `BrowserExtensions/Chrome/picker.js` (M, +181/-15)
- `BrowserExtensions/Chrome/popup.css` (A, +49/-0)
- `BrowserExtensions/Chrome/popup.html` (A, +35/-0)
- `BrowserExtensions/Chrome/popup.js` (A, +100/-0)
- `BrowserExtensions/Chrome/scanner.js` (A, +333/-0)
- `ImageGallery.xcodeproj/project.pbxproj` (M, +2/-2)
- `ImageGallery/App/AppDelegate+URLScheme.swift` (M, +54/-1)
- `ImageGallery/Features/BrowserExtension/BrowserExtensionInstallFlow.swift` (M, +16/-3)
- `ImageGallery/Features/BrowserExtension/BrowserExtensionIntegration.swift` (M, +15/-2)
- `ImageGallery/Features/BrowserExtension/ChromiumHostInstaller.swift` (M, +1/-1)
- `ImageGalleryInfo.plist` (A, +15/-0)
- `ImageGallerySafariExtension/Resources/background.js` (M, +17/-6)
- `ImageGallerySafariExtension/Resources/manifest.json` (M, +12/-4)
- `ImageGallerySafariExtension/Resources/picker.css` (M, +75/-17)
- `ImageGallerySafariExtension/Resources/picker.js` (M, +181/-15)
- `ImageGallerySafariExtension/Resources/popup.css` (A, +49/-0)
- `ImageGallerySafariExtension/Resources/popup.html` (A, +35/-0)
- `ImageGallerySafariExtension/Resources/popup.js` (A, +100/-0)
- `ImageGallerySafariExtension/Resources/scanner.js` (A, +333/-0)
- `ImageGallerySafariExtension/SafariWebExtensionHandler.swift` (M, +14/-6)
- `ImageGalleryTests/BrowserExtensionInstallFlowTests.swift` (M, +6/-0)
- `ImageGalleryTests/BrowserExtensionIntegrationTests.swift` (M, +16/-0)
- `ImageGalleryTests/ChromiumHostInstallerTests.swift` (M, +1/-1)
- `scripts/install-chrome-native-host.py` (M, +1/-1)
- `scripts/package-chrome-extension.sh` (M, +6/-1)
- `scripts/sync-browser-extensions.sh` (M, +1/-1)
- `scripts/tests/picker_dom_test.mjs` (M, +194/-5)
- `scripts/tests/safari_popup_test.mjs` (A, +63/-0)
- `scripts/tests/test_browser_extension_contracts.py` (M, +16/-4)
- `scripts/tests/test_web_extension_contracts.py` (M, +2/-2)
- `scripts/tests/web_extension_runtime_test.mjs` (M, +39/-1)

### ui-tests（7）

- `ImageGalleryUITests/DuplicateReviewUITest.swift` (M, +3/-7)
- `ImageGalleryUITests/ImmersiveViewTest.swift` (M, +3/-4)
- `ImageGalleryUITests/ImportTest.swift` (M, +32/-39)
- `ImageGalleryUITests/LibraryBackupSettingsUITest.swift` (M, +1/-2)
- `ImageGalleryUITests/PhotoColorLabelUITest.swift` (A, +99/-0)
- `ImageGalleryUITests/SearchTest.swift` (M, +7/-10)
- `ImageGalleryUITests/SidebarGridResizeTest.swift` (M, +2/-3)

### docs（7）

- `BrowserExtensions/README.md` (M, +2/-2)
- `docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md` (M, +14/-11)
- `docs/configuration.md` (M, +0/-1)
- `docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md` (A, +36/-0)
- `docs/features.md` (M, +2/-4)
- `docs/README.md` (M, +2/-0)
- `docs/ROADMAP.md` (M, +4/-0)

### tooling（1）

- `scripts/run-static-analysis.py` (M, +10/-0)