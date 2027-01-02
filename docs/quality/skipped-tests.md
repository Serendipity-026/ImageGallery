---
id: STANDARD-SKIPPED-TESTS
title: 跳过与条件测试台账
type: standard
status: active
version: 1.0
created: 2027-01-02
updated: 2027-01-02
scope: ImageGalleryTests / ImageGalleryUITests
---

# 跳过与条件测试台账

测试源码中的 `XCTSkipUnless` / `XCTSkipIf` / `XCTSkip` / `@Test(.disabled)` 必须在本表
登记：说明触发条件、原因、替代验证方式与复核周期。`scripts/tests/test_testing_config_contracts.py`
扫描测试目标并核对每个文件登记的跳过点数量与源码一致；新增或删除跳过点时同步更新本表。

| 文件 | 测试 / 位置 | 跳过条件 | 原因 | 替代验证 | 复核周期 |
|---|---|---|---|---|---|
| ImageGalleryTests/Persistence/PhotoStorageTests.swift | `managedPhotosDirectoryIsIncludedInBackups` | `@Test(.disabled)` | macOS 的 Time Machine 排除属性在 Xcode 测试宿主中不可稳定读取 | 按 [发布检查清单](../v1.0-release-checklist.md) 在签名发布版人工核对受管目录属性 | 每次发布候选 |
| ImageGalleryTests/Performance/PerformanceBaselineTests.swift | `setUpWithError`（重算/搜索/网格/缩略图缓存基线） | `IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES != 1` | 性能基线按需运行，避免常规单测受机器负载影响 | 发布或性能变更时显式设置环境变量跑基线，并对照 [性能基准](../../PERFORMANCE_BASELINES.md) | 性能相关改动 / 发布候选 |
| ImageGalleryTests/Performance/PhotoViewerPerformanceBaselineTests.swift | `setUpWithError`（12/24/48 MP 解码基线） | `IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES != 1` | 同上，大图解码依赖本机性能稳定 | 设置环境变量后运行本套件并记录耗时 | 性能相关改动 / 发布候选 |
| ImageGalleryUITests/Regression/PerformanceBaselineTests.swift | `setUpWithError`（冷启动/侧栏切换/滚动/窗口缩放基线） | `IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES != 1` | UI 性能基线为 opt-in，需隔离偏好域 | 设置环境变量后串行运行 `run-ui-smoke.sh` 或对应套件 | 性能相关改动 / 发布候选 |
| ImageGalleryUITests/Library/SidebarGridResizeTest.swift | `test_wideGridRecoversAfterNarrowRelaunch` | 窗口宽度 `< 1000` | 需要宽参考窗口才能测量列宽与恢复行为 | 在宽窗（≥1000 pt）环境重跑；窄窗布局由 `NarrowLibraryWindowTest` 覆盖 | 每季度 |
| ImageGalleryUITests/Viewer/Playback/PlaybackRecoveryKeyboardTests.swift | `test_spaceRetriesAfterPlaybackFailure` | `!isFullKeyboardAccessEnabled` | 需要系统开启全键盘访问才能走键盘播放控制路径 | 在开启“键盘导航”的系统上运行；键盘路由由 `PlaybackRecoveryTests` 等单元测试兜底 | 每季度 |
| ImageGalleryUITests/Viewer/Playback/PlaybackRecoveryKeyboardTests.swift | `test_tabAndSpaceRequestExternalOpenOfMissingFile` | `!isFullKeyboardAccessEnabled` | 同上，Tab 焦点顺序依赖全键盘访问 | 开启全键盘访问后重跑；缺失文件外开由单元测试覆盖 | 每季度 |
| ImageGalleryUITests/Viewer/Playback/MediaPlaybackUITest.swift | `FullKeyboardPlaybackUITestBase.verifyTabFromTimelineAndSpace` | `!isFullKeyboardAccessEnabled` | 同上，验证胶片带 Tab 与空格播放切换 | 开启全键盘访问后重跑整套 `run-ui-smoke.sh` | 每季度 |
| ImageGalleryUITests/Viewer/SharedTransitionUITest.swift | `RealPDFReadingUITest.test_systemGuide` | 未注入 `uiTestImportPayload` 夹具 | 系统指南 PDF 由测试进程外夹具注入，缺失时不执行 | 通过 `run-ui-smoke.sh` 注入夹具后重跑；转场状态由 `PhotoViewerSharedTransitionStateTests` 覆盖 | 每次修改转场 / 每季度 |
| ImageGalleryUITests/Regression/LibraryScaleUITest.swift | `test_gridAtScale` | 未设置 `IG_SCALE_PROFILES` / `IG_SCALE_APP` / `IG_SCALE_ID` | 需要 `scripts/library-scale.py` 生成大规模图库与独立应用路径 | 运行 `python3 scripts/library-scale.py` 后执行本测试并记录规模与耗时 | 发布候选 / 每季度 |
