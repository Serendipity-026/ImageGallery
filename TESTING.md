---
id: TEST-GUIDE
title: ImageGallery 测试指南
type: test
status: active
version: 1.0
created: 2026-12-13
updated: 2027-01-02
scope: 测试与发布验证
---

# ImageGallery 测试指南

## AI 专项验证

[AI-02](docs/evidence/ai/AI-02/README.md) 定向运行 LocalVisionTests 和 LocalVisionUITest。用合成 JPEG 验证方向、尺寸、特征、质量信号、缓存与任务取消，隔离图库验证单张详情分析和清除。同步回归 PhotoColorLabelUITest 的评分与色标操作。

[AI-01](docs/evidence/ai/AI-01/README.md) 定向运行 SettingsCategoryTests、AIEngineDetectionTests、AISettingsUITest 和 SettingsWindowIsolationTest。界面测试要求测试 Mac 可运行 Vision，外部应用无需安装。

在 Mac 上执行 `bash scripts/ai/run.sh 3` 快检，使用 `bash scripts/ai/run.sh 10000` 采集累计基准。仅在信任本机已安装工具时显式追加 `--versions`。按[实验说明](docs/evidence/ai/AI-00/README.md)人工核对发现结果、子进程状态和性能。测试过程中不要修改运行中的脚本。应用集成后另测离线、拒绝、取消、跨库隔离和撤销。

## Design System 2.1 验证流程

调整材质、透明度、通知背景和分隔线时，复跑 [DS-01.4 材质矩阵](docs/evidence/phase19/ds21/DS-01.4/README.md)。使用独立测试库，分别覆盖普通、减少透明度及增强对比度。确认搜索浮层覆盖彩色素材，检查弹窗操作区、消息中心撤销和缩放提示。进程内参数只验证应用绘制分支，系统实时切换需另行记录。

调整字体时，按 [DS-02.1 字阶映射](docs/evidence/phase19/ds21/DS-02.1/README.md)复测。运行 TypographyDynamicTypeTests 和四项窗口用例，用 `python3 scripts/scans/typography-audit.py` 比较默认字阶、局部字重和 AppKit 测宽。系统字体解析与实际多语言排版分开验收。

简体中文排版按 [DS-02.2](docs/evidence/phase19/ds21/DS-02.2/README.md)复测。运行 TypographyBaselineUITest 测量 9 组标签和控件，检查拼音输入法标记、模板提示和重名预览。用 TypographyDynamicTypeTests 比较标准和窄窗下的长说明行高。

按 [DS-02.3 属性与数字](docs/evidence/phase19/ds21/DS-02.3/README.md)复测数字布局。运行 NumericTypographyTests、MediaPlaybackTimeTests 和混合素材列表用例，检查日期与文件大小的实际文字边缘。复跑音视频播放、窄窗及翻页路径。

按 [DS-02.4 长文本](docs/evidence/phase19/ds21/DS-02.4/README.md)复测简中长文件名和路径。运行 LongTextUITest、FilePathReadoutTests 和 TypographyDynamicTypeTests。检查折叠时扩展名、展开后控制位置、未设置位置与窄窗说明。复制测试只写入独立剪贴板。

按 [DS-03.1 横向锚点](docs/evidence/phase19/ds21/DS-03.1/README.md)复跑 HorizontalAnchorUITest、DarkHorizontalAnchorUITest、NarrowLibraryWindowTest 和 SidebarGridResizeTest。先检查元素边界，再检查标题字形、首列与分组文字的实际位置。

按 [DS-03.2 纵向节奏](docs/evidence/phase19/ds21/DS-03.2/README.md)复跑 VerticalRhythmUITest 与 DarkVerticalRhythmUITest，检查设置标题、首行、说明、恢复区和单项详情备注前后间距。配合 HorizontalAnchorUITest、DarkHorizontalAnchorUITest 的批量详情截图，核对分隔线位置。用 TypographyBaselineUITest 与 LongTextUITest 复核基线和展开长路径。

按 [DS-03.3 光学居中](docs/evidence/phase19/ds21/DS-03.3/README.md)复跑 ToolbarBadgeTests、LightArtworkSurfaceUITest、DarkArtworkSurfaceUITest，检查徽标像素范围、筛选按钮边缘点击与状态切换。用 LightDesignSurfaceUITest 和 DarkDesignSurfaceUITest 复核主窗口及设置侧栏键盘导航。

按 [DS-03.4 弹窗比例](docs/evidence/phase19/ds21/DS-03.4/README.md)复跑 DialogLayoutUITest、FormDialogLayoutUITest、FormDialogUITest、RenamePreviewUITest、ShortcutsDialogPresentationUITest、SmartFolderDialogPresentationUITest、WebImageDialogUITest 和 WebPageDialogUITest。核对 500 pt 高窗口内的弹窗边界、末行可见性、错误反馈和底部居中操作。

按 [DS-04.1 按钮族](docs/evidence/phase19/ds21/DS-04.1/README.md)复跑 ActionButtonLayoutTests、DesignGalleryUITest、FilterPanelUITest、LightArtworkSurfaceUITest、DarkArtworkSurfaceUITest。核对禁用、加载与恢复前后的按钮边界，检查关闭与工具栏按钮的边缘点击。

按 [DS-04.2 选择控件](docs/evidence/phase19/ds21/DS-04.2/README.md)复跑 SelectionControlsUITest、DesignGalleryUITest、ContentViewModelBatchTests 和 BatchInfoInspectorUITest。核对双标签互斥、起止日期独立开关、键盘焦点边界、禁用恢复与批量混合状态。

按 [DS-04.3 输入与编辑](docs/evidence/phase19/ds21/DS-04.3/README.md)复跑 ToolbarSearchFieldCoordinatorTests、SearchTest、SearchSuggestionTest、FormDialogUITest 和音视频备注测试。人工补验时使用简体拼音，在已有文字中间组词，方向键换候选，Escape 取消组合，确认候选后再按回车提交。核对错误提示只在变化时播报。

按 [DS-04.4 连续调节](docs/evidence/phase19/ds21/DS-04.4/README.md)复跑 ContinuousSliderTests 和 SidebarGridResizeTest、ImmersiveViewTest、VideoPlaybackUITest、AudioPlaybackUITest、VideoAudioNavigationUITest 中的滑块用例。核对拖动到端点、脱离预设微调、播放与暂停定位、方向键不切换素材。用 macOS 鼠标点击拖动复测设置值。

按 [DS-04.5 素材控件](docs/evidence/phase19/ds21/DS-04.5/README.md)复跑 RatingChoiceTests、PhotoInfoInspectorPresentationTests、FeedbackPresentationTests、PhotoColorLabelUITest、TagTest、SelectionControlsUITest 和 DesignGalleryUITest。核对详情修改、图库回显、列表清除、混合值、色标换行、标签切换与进度取消。

按 [DS-10.4 符号清册](docs/evidence/phase19/ds21/DS-10.4/README.md)运行 `bash scripts/scans/symbol-inventory.sh --check`。SymbolInventoryUITest 和 DarkSymbolInventoryUITest 检查缩放按钮准确名称、两端禁用方向和详情选中态。AudioPlaybackUITest 检查静音及零音量恢复。

DS-09.1 按[术语表回归](docs/evidence/phase19/ds21/DS-09.1/README.md)检查菜单、按钮、提示和设置。运行 `python3 scripts/terminology-audit.py` 比对目录与[三语术语表](docs/design/terminology.md)，构建后追加 `--app <ImageGallery.app 路径>` 检查资源是否实际打包。

DS-09.2 按[空状态与引导](docs/evidence/phase19/ds21/DS-09.2/README.md)运行空图库、窄窗、项目和标签总览用例。分别验证清除搜索与清除筛选后另一项仍生效，最后检查原素材可选且侧栏范围保留。

DS-10.3 按[实窗对照](docs/evidence/phase19/ds21/DS-10.3/README.md)重采设置、筛选、改名和评分色标。按附件名配对同轮窗口，分别标注操作、版本、环境与实验。

[DS-10.4 交付核验](docs/evidence/phase19/ds21/DS-10.4/README.md)汇总十组取舍、现行符号清册、定向回归和 Release 展示入口检查。

DS-10.2 按[状态矩阵](docs/evidence/phase19/ds21/DS-10.2/README.md)验证三语、宽窄、明暗与辅助功能组合。复测方向键选择、焦点、禁用同步和加载取消，再运行正式设置、筛选与评分回归。

DS-10.1 按[基础样本](docs/evidence/phase19/ds21/DS-10.1/README.md)运行 DesignGalleryUITest。检查浅色常规和深色窄版的三组样本、两列位置、生产色与候选色、间距与阴影，确认能返回组件页。

DS-09.4 按[本地化复核](docs/evidence/phase19/ds21/DS-09.4/README.md)检查三语主窗口与快捷键。构建前可运行 `python3 scripts/localization-catalog-audit.py --check --all-keys`，构建后用 `--app` 指定应用核对编译值。

DS-09.3 按[风险与恢复](docs/evidence/phase19/ds21/DS-09.3/README.md)串行检查隔离图库。核对选中与全部的范围、Return 与 Esc、部分导入失败时重选取消、播放重试、撤销和永久删除后旧操作失效。

DS-08.3 按[密度取舍](docs/evidence/phase19/ds21/DS-08.3/README.md)运行 DensityPreferenceUITest。复用同一隔离偏好域，逐次核对 DS083 中的工具栏尺寸、设置间距与圆角、图库实测间距。标准档与不传样稿参数时均应恢复自定义间距 9 pt。

DS-08.2 按[密度实验](docs/evidence/phase19/ds21/DS-08.2/README.md)串行运行宽窄窗三档及展示页。核对 DS082 日志中的完整属性、日期来源剩余空间、星级边框交集与实际点击。标准档直接读取默认布局。

DS-08.1 按[工作流基线](docs/evidence/phase19/ds21/DS-08.1/README.md)运行 WideWorkflowBaselineUITest、NarrowWorkflowBaselineUITest。比较 DS081 日志和 design-workflow 截图，按滚动视口区分完整与部分露出。辅助功能树中存在屏外节点，详情字段需连同配套控件一起测量。

DS-07.5 运行 [AsyncFeedbackUITest 与 ReducedAsyncFeedbackUITest](ImageGalleryUITests/Regression/AsyncFeedbackUITest.swift)。对照 design-async 两组截图，检查取消和重新确认、消息重开与撤销、播放失败、重试加载及恢复。延迟与注入只用于隔离样本。另测 UndoTest、DelayedMediaNavigationUITest、VideoPlaybackUITest/test_videoPlaybackFailureAndRetry、RecycleBinTest/test_deleteConfirmationEscapeKeepsPhoto，单元测试覆盖 ContentViewModelToastQueueTests、ToastInfoTests、FeedbackPresentationTests、MediaPlaybackSessionTests、PhotoViewerImageRequestTests 与 PhotoViewerZoomTests。

DS-07.4 运行 PhotoViewerSharedTransitionStateTests、PhotoViewerSharedTransitionGeometryTests 和 [查看器转场实窗用例](ImageGalleryUITests/Viewer/SharedTransitionUITest.swift)中的 SharedTransitionUITest、InterruptedViewerUITest、MarkdownTransitionUITest、ReducedMotionTransitionUITest。另跑 ImmersiveViewTest 的 test_viewerReturnPreservesThumbnailFrame 与 test_dismissViewerWithEscape。查看 DS074 日志，核对返回前后同一缩略图的矩形、选中、键盘焦点和转场轮次。仅 InterruptedViewerUITest 在隔离 Debug 进程中延长飞行时间以便中途按键，不能用它测正式动效时长。

DS-07.3 运行 PhotoViewerZoomTests、PhotoViewerImageRequestTests、ViewerToolbarActionsTests 和 [ImmersiveViewTest](ImageGalleryUITests/Viewer/ImmersiveViewTest.swift) 中的 test_zoomAndNavigationStayInSync、test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable、test_zoomSliderKeyboardBoundaries、test_immersiveNavigation_arrowsAndDismiss。比较 design-zoom 三张窗口截图，检查计数、按钮边界、提示位置和切图后倍率。触控板另用偏离中心的指针连续捏合再反向，观察锚点是否漂移。

DS-07.2 运行 [PanelContinuityUITest 与 InspectorScrollUITest](ImageGalleryUITests/Regression/PanelContinuityUITest.swift)。前者在隔离窗口使用 60 张小图，依次核对中段、底边、主动滚动、搜索退出及方向键。查看日志中的 DS072 行，比较首个完整行的素材标识、列数和相对纵坐标，关闭误差最多 1 pt。后者用短窗验证筛选展开、详情滚动与备注编辑退出。缩略图使用小尺寸测试样本，主样本副本总量上限为 3 MiB。

按[连续操作记录](docs/evidence/phase19/ds21/DS-07/README.md)运行 ToolbarFeedbackUITest，核对按住筛选后拖离时底色是否立即解除、松手是否取消，点击和 Esc 是否仍然有效。复跑 WideContinuityUITest、NarrowContinuityUITest。用 DesignGalleryUITest/test_densitySamplesKeepCommonWidth 对照三档密度，保留浅色与深色窄窗截图。

状态色变动时复跑 SidebarStyleTests 和 [DS-01.3 窗口测试](docs/evidence/phase19/ds21/DS-01.3/README.md)。使用实际文字色和合成底色检查失焦、悬停、按下与选中。按[精修记录](docs/evidence/phase19/ds21/DS-01.3/refinement/README.md)检查鼠标与键盘焦点切换、辅助显示勾号、重命名高度和工具栏计数。

共享底色变动时，运行 ContentCanvasPaletteTests 和 [DS-01.2 四组配对窗口测试](docs/evidence/phase19/ds21/DS-01.2/README.md)。统一素材、缩放与选中项，分别检查画布和面板的明度方向、筛选条件行保存入口、搜索遮罩及作品边缘。测试素材 apollo.jpg 与 [NASA 原图引用](docs/evidence/phase19/01/README.md)对应的归档副本保持一致。

按[主计划子项](docs/plans/master-plan.md#ds21)选择受影响的正式页面，沿用下方 Phase 19 矩阵。按[证据索引](docs/evidence/phase19/README.md)记录复现条件。检查文字合成对比度至少 4.5∶1，必要边界与焦点至少 3∶1。涉及布局时对照宽窗、窄窗与短窗，涉及文案时覆盖简中、繁中及英文，涉及动效时验证中断和减少动态效果。区分进程内模拟与系统实测。

运行 `python3 scripts/document-status-audit.py` 和 `python3 scripts/check-docs-links.py` 检查子项顺序、证据及链接。变更展示页时运行 `./scripts/design_gallery.sh --verify-release` 核对发布边界。

## 既有基线与验证入口

[设计系统 2.0 全局视觉验收](docs/evidence/phase19/visual-acceptance/README.md)包含三语明暗筛选、窗口重启、辅助功能、转场和动作色对比度的复跑范围。

[正式页面组件迁移检查](docs/evidence/phase19/component-migration/README.md)列出静态检查、逐页回归和保留的例外。

[设计系统 2.0 定向测试](docs/evidence/phase19/design-gallery/README.md)包含独立启动、焦点往返、重命名校验、搜索键盘路由、备注保存、弹窗长文案、删除保护、消息撤销、错误恢复、动效与减少动态效果、配色验证和发布入口检查。

> 更新日期：2026-12-17
> 本指南维护复验步骤。初始问题见[12 月 12 日审查](docs/reviews/2026-12-12-worktree-review.md)，后续复验见[Phase 16 记录](docs/reviews/PHASE16-2026-12-12.md)和[Phase 17 记录](docs/reviews/PHASE17-2026-12-13.md)。

## 分级验证

见[验证等级](docs/standards/quality-gates.md)与[健康报告](docs/quality/engineering-health.md)。Quick、Standard、Full 分别使用静态、单元、完整矩阵。测试宿主不能稳定读取 Time Machine 排除属性，签名发布版仍需人工核实。

工程配置对 `ImageGallery`、`ImageGalleryTests`、`ImageGalleryUITests` 三个目标的 Debug 与 Release 均启用 `SWIFT_TREAT_WARNINGS_AS_ERRORS = YES`，本机构建与 CI 同口径。CI 的单元测试以 `-enableCodeCoverage YES` 运行，`xcrun xccov view --report --json` 的结果经 `scripts/coverage-summary.py` 汇总为覆盖率基线（总览、目标、分层与关键事务范围），写入 job summary 并随 `coverage-<run_id>` artifact 归档。`Coverage report` 步骤同时以 `--baseline scripts/coverage-baseline.json` 把 `ImageGallery.app` 行覆盖率与基线比较：2027-01-02 基线 **40.59%**（run 53278103711），允许 **1.0pp** 波动（下限 39.59%），低于下限时步骤失败，但仍先输出摘要与判定结果并上传 artifact；收紧基线时更新该文件并说明来源，不得放宽容差掩盖下降。跳过与条件测试登记在[跳过与条件测试台账](docs/quality/skipped-tests.md)，由 `scripts/tests/test_testing_config_contracts.py` 核对每个文件的跳过点数量与源码一致。

## 测试文案与语言参数化

UI 测试进程与 app 进程分离，读不到 app 编译后的 `Localizable.strings`；同时断言不应该把中文显示文本写死。`TestSupport/TestCopy.swift` 读取由 `python3 scripts/export-test-strings.py` 从 `ImageGallery/Localizable.xcstrings` 生成的 `TestSupport/TestLocalizations.json`（随两个测试目标编译），预期文案一律写成：

```swift
XCTAssertEqual(cell.value as? String, TestCopy.string("photoRatingSelected"))
XCTAssertEqual(label, TestCopy.format("selectedCount", 3))
```

macOS 自带的菜单与工具栏标题（文件、设置…、窗口、服务、拷贝、更多工具栏项）不在 String Catalog 中，走 `TestSystemCopy` 的小表。`BaseUITestCase` 以 `TestLanguage.active` 启动 app（`-AppleLanguages` / `-AppleLocale` 与预期解析同一语言），默认简体中文；也可通过环境变量 `IG_TEST_LANGUAGE=zh-Hans|zh-Hant|en` 覆盖。

`ImageGallery.xctestplan` 提供两个测试配置：`Simplified Chinese`（`zh-Hans` / `CN`，默认）与 `English`（`en` / `US`，环境变量 `IG_TEST_LANGUAGE=en`）。运行整个计划时两套配置各跑一遍；只跑其中一种可在命令行加 `-test-configuration "English"` 或 `-test-configuration "Simplified Chinese"`。新增语言配置时必须同时设置语言、区域与匹配的 `IG_TEST_LANGUAGE`，`scripts/tests/test_testing_config_contracts.py` 会校验配置集合、基准性能开关与取值一致。`scripts/tests/test_test_strings_contracts.py` 校验目录 JSON 与 `Localizable.xcstrings` 同步、测试中引用的每个 key 都有三语译文，并检查两个测试目标都编入 `TestSupport`。`scripts/export-test-strings.py --check` 已接入 `scripts/run-static-analysis.py` 的 `test-strings` 门禁；修改 xcstrings 后重新生成 JSON。

显式验证三语的测试（`Phase6VisualAndLocalizationTest`、`DesignGalleryUITest`、`LocalizedFilterPanelUITest` 等）保留各自的语言矩阵字面量；夹具文件名、markdown 内容、失败诊断说明仍可使用中文，不属于待解析的产品文案。

## 运行时测试门槛

最新提交（包括重构、治理与文档提交）必须在 `test` workflow 的 `Build and Test` job 上通过运行时测试：该 job 按 `ImageGallery.xctestplan` 的 `Simplified Chinese` 与 `English` 两个配置各运行一遍 `ImageGalleryTests`，上传 `xcresult-<run_id>` 与 `coverage-<run_id>`，并因工程开启 warnings-as-errors 而对 Swift 告警失败。PR 模板与[发布检查清单 §4.3](docs/v1.0-release-checklist.md#43-发布前运行时验证必做)要求附上 run URL / xcresult；静态门禁全绿不能替代运行时结果。本机无法启动测试会话时，以推送后 CI 结果为准。

UI 冒烟在可交互图形会话运行 `scripts/run-ui-smoke.sh`（8 个主链路用例）；完整 `ImageGalleryUITests` 目标用同一脚本的 `--suite`（跳过用例筛选，产物为 `Suite.xcresult` 与 `ui-suite.log`，耗时明显更长，适合发布候选或夜间在图形会话运行）。发布前必跑冒烟并记录环境、耗时与结果包（见发布检查清单 §4.3）。CI 托管 runner 无交互桌面，仅能通过 `workflow_dispatch` 且 `ui_tests=true` 手动触发完整 UI 套件。

## 本轮回归场景

[产品成熟度提升计划](docs/design/PRODUCT-MATURITY-PLAN-2026-12-12.md)中，恢复和导入场景对应 Phase 15，辅助功能断言对应 Phase 16，播放与焦点对应 Phase 17。视觉复验对应 Phase 18，后续交互、工作流、性能与交付验收见 Phase 19–22。

[Phase 15 记录](docs/reviews/PHASE15-2026-12-12.md)列出已执行的场景和复跑方式。使用独立临时图库、独立偏好域和生成样本，按第 4 节隔离数据。对恢复操作使用测试替身模拟失败，避免更改生产目录权限。

| 场景 | 操作 | 通过条件 |
|---|---|---|
| 取消恢复 | 预检完成后取消发布。另写入旧版请求，模拟删除失败、恢复权限后再次启动 | 取消后无可执行文件，旧请求不执行，用户可重新选择原备份 |
| 恢复回滚 | 原图库保留期设为 90 天，放入已删除 7 天的样本。备份设为 1 天，在目录替换后、正式数据库打开前模拟中断并重启 | 旧图库和 90 天设置一同恢复，启动清理后样本仍在。另测成功提交采用备份设置 |
| 混合导入 | 延迟图片下载，依次提交网页和第二批图片，再交换顺序。加入取消和迟到的完成通知 | 各批只结束一次，后续确认不打断前一批，旧通知不影响新任务 |
| 媒体辅助功能 | 检查音视频、文档、网页链接的网格提示及实际打开动作 | 音视频提示预览且不读图片尺寸，网页提示外开，播放器失败后可手动选择外开 |
| 播放与焦点 | 覆盖不可定位素材、定位中断、快速切换、退出和文件失效。开启键盘导航后双向遍历播放器 | 进度与实际位置一致，仅当前项可发声，滑块在首次调整前已有可见焦点。记录键盘导航和 VoiceOver 实测条件 |

### Phase 19 全局设计复验

依据[十批执行指令](docs/design/PHASE19-POLISH-2026-12-13.md)和[设计系统实施规范](docs/design/design-system.md)，每批选取变更涉及的场景定向复测。最终验收覆盖以下维度，记录实际组合和未覆盖项。只使用隔离图库、独立偏好和有权使用的素材。

|维度|必测场景|检查重点|
|---|---|---|
|窗口|690 × 500、1280 × 800、1440 × 900、大显示器和不同显示缩放|窄窗溢出、宽窗行长、缩放、面板显隐和连续拖动|
|外观与语言|浅色、深色、增强对比度、减少透明度、减少动态效果；简中、繁中、英文|六组样稿均做明暗对照。三语言复核短窗、长标题与弹窗。记录实际前景背景对比度和焦点|
|摄影|黑白、高调人像、暗调、高饱和、横幅风景、竖幅人像、全景、透明 PNG、设计海报|边缘、偏色、缩略图识别、透明底、横竖混排和评分基线|
|混合媒体|视频、音频、PDF、Markdown、网页链接及失效文件|控制区避让、读数、焦点、连续切换、外开、恢复和返回位置|
|图库与交互|空库、少量、大库；单选、多选、编辑、加载、失败、撤销|记录样本数。复测右键、菜单、拖放、触控板、Tab 双向、Esc、快捷键、焦点恢复及标准与减弱动效录屏|

在[证据索引](docs/evidence/phase19/README.md)追加每批记录。截图只保留测试窗口，剔除个人路径和无关桌面信息。对照保持素材、窗口、缩放和选择一致。几何夹具可用于自动化，摄影观感需另行复核。缺少显示器、输入设备或系统设置时，说明跳过原因及复测条件。

每批更新文档后在仓库根目录执行以下检查。

~~~sh
git diff --check
python3 scripts/document-status-audit.py
python3 scripts/check-docs-links.py
~~~

涉及代码时另跑相关单元与界面测试和 `scripts/run-acceptance.sh --static-only`。NP-1912 在可交互 macOS 会话运行 `scripts/run-acceptance.sh --keep`，归档各阶段日志、跳过项、结果包位置和人工复核结论。全量通过与真实素材观感分开判定。

### Phase 19 定向复跑

[Phase 19 双面板回归](docs/design/PHASE19-POLISH-2026-12-13.md)在默认宽度核对简体中文的五个类型按钮是否等高、同排且可点。英文浅色与繁体深色需验证按钮均位于面板内部、无重叠，长文案可按三加二排列。变窄时继续测换行，保持选择与清除可用。验证短窗页脚、长标签的展开与收起、单选和批量混合值、切换素材时的焦点与备注。与 Phase 18 的结果分开记录。

~~~sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/PhotoInfoInspectorPresentationTests \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryTests/InkPaletteTests \
  -only-testing:ImageGalleryUITests/FilterPanelUITest \
  -only-testing:ImageGalleryUITests/ViewerVisualBaselineScreenshotTest \
  -only-testing:ImageGalleryUITests/BatchInfoInspectorUITest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_smartFolderFormHasTitleAndCreatesFromFilter \
  -only-testing:ImageGalleryUITests/TagTest/test_longTagListsExpandInFilterAndPhotoInspector \
  -only-testing:ImageGalleryUITests/AudioPlaybackUITest/test_audioInspectorNoteDoesNotStartPlayback \
  -only-testing:ImageGalleryUITests/LocalizedFilterPanelUITest \
  -only-testing:ImageGalleryTests/ContentViewModelBatchTests \
  -only-testing:ImageGalleryUITests/MixedViewerSequenceTests/test_forwardPlayingAndBackwardPausedKeepInspectorInSync \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testColorLabelCanBeSetAndCleared
~~~

[图库与详情复测](docs/evidence/phase19/02/README.md)使用同一组照片核对宽窄窗口与两种外观。定向执行 `ImageGalleryUITests/NarrowLibraryWindowTest/test_returnFromViewerDetailsRestoresNarrowLibraryGeometry`，验证 Esc 先关详情、返回后恢复侧栏、原窗口尺寸与选中缩略图位置。按素材 ID 比对窗口快照，位置和尺寸误差均不超过 1 点。

[Phase 19 网格回归](docs/evidence/phase19/README.md)覆盖 108 点评分阈值、横竖图基线、单元格复用、缩放、侧栏、多选、查看器返回和转场。手动比较时打开文件名，切换默认与 8 点间距，再恢复原设置。检查极宽图的中心点击、星标逐颗点击和窄格的紧凑评分。

~~~sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/NativePhotoGridColumnPolicyTests \
  -only-testing:ImageGalleryTests/NativePhotoGridInteractionPolicyTests \
  -only-testing:ImageGalleryTests/NativePhotoCellAccessibilityTests \
  -only-testing:ImageGalleryUITests/GridDesktopInteractionTest \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_viewerReturnPreservesThumbnailFrame \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_viewModeRoundTripPreservesViewerReturnAnchor \
  -only-testing:ImageGalleryUITests/SharedTransitionUITest
~~~

[Phase 18 设计回归](docs/reviews/PHASE18-2026-12-13.md)使用隔离测试库。运行完整矩阵后用 `xcrun xcresulttool export attachments --path <UI.xcresult> --output-path <新的附件目录>` 导出。按[窗口对照](docs/evidence/phase18/README.md)核对同名附件，保留应用区域并排除菜单栏、个人路径。检查图片与内容是否仍占主导，面板、设置分段和弹窗的选中边界是否一致，长按钮、固定页脚、取消与默认动作是否可达。NarrowLibraryWindowTest 必须实测 690 × 500 点，ShortWindowFilterUITest 仅验证高度。真实窗口拖动的连续性需单独验证。

[Phase 17 播放回归](docs/reviews/PHASE17-2026-12-13.md)使用 MixedViewerSequenceTests 检查 PNG、视频、音频、PDF、Markdown 的双向顺序、信息面板和资源释放。运行前打开 macOS 键盘导航，检查音频、视频和两个失败页键盘用例均执行。对照 volume-tab-focus、timeline-tab-focus 附件，确认方向键调整前已显示焦点环。缓冲、拖动中切换通过会话测试验证，记录时与实际鼠标拖动、网络拥塞分开。

文档改动可先运行 `python3 scripts/document-status-audit.py`，它只比对 NP 编号和计划内状态。随后运行静态矩阵，分别记录静态分析和扫描器自测的退出结果。单元测试按 XCTest 和 Swift Testing 分列，单项多次断言失败只计一个失败用例，跳过项另列。

## 1. 发布前默认矩阵

一条命令跑完整矩阵，并给出可判定的结论：

```bash
scripts/run-acceptance.sh                 # 静态门禁 + 扫描器自测 + 单元 + UI + Release 构建 + 发布门禁
scripts/run-acceptance.sh --static-only   # 只跑静态部分，秒级
scripts/run-acceptance.sh --unit-only     # 静态 + 单元/集成
scripts/run-acceptance.sh --skip-ui       # UI 需要可交互图形会话
```

脚本逐项记录 exit code，把每个 stage 的 PASS/FAIL、耗时与结果包路径打成一张表；任何一项失败都以非 0 退出，`--report <path>` 额外输出 Markdown 结论，`--keep` 保留派生数据以便排查。单个用例的排查仍按 §3 的定向命令进行。

需要完全自定义路径时，手写矩阵如下（每项都必须单独检查 exit code）：

```bash
# 每轮矩阵使用唯一 ID；后续每一项都必须单独检查 exit code。
RUN_ID="release-$(date +%Y%m%d-%H%M%S)"

# 1. 静态与本地化检查
python3 scripts/run-static-analysis.py

# 2. 扫描器自测
python3 -m unittest discover -s scripts/tests -v

# 3. 单元/集成测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-Unit-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID-Unit.xcresult" \
  test

# 4. UI 测试
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-UI-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID-UI.xcresult" \
  test

# 4b. UI 冒烟子集（可交互图形会话；快速验证选择/删除、回收站、导入、查看器、色标）
scripts/run-ui-smoke.sh

# 4c. 完整 UI 套件（可交互图形会话；发布候选或夜间运行，耗时明显更长）
scripts/run-ui-smoke.sh --suite

# 5. Release 配置和项目门禁
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -configuration Release \
  -destination 'platform=macOS' \
  build
ruby scripts/release-gate.rb

# 6. 差异格式
git diff --check
```

NP-801 最终基线是 866 项 Swift Testing 测试和 37 项 XCUITest 通过。数量会随后续任务变化；验收看当次矩阵的 Unit/UI result bundle 组合，不要把“单一全绿”误解为两个 target 必须写入同一 bundle，也不用文档中的旧数字反推成功。

## 1.1 本机可运行性：Debug 与 Release 的签名差异

仓库没有配置 `DEVELOPMENT_TEAM`，也没有描述文件，构建走 **ad-hoc 签名**。在这种签名下同时开启 App Sandbox，应用会在启动瞬间以 SIGTRAP 退出（exit 133），test runner 根本无法建立连接——这是本套测试长期“从未在本机跑过”的根因。因此两类配置从 2026-11-16 起明确分工：

| 设置 | Debug（app target） | Release（app target） |
|---|---|---|
| `CODE_SIGN_ENTITLEMENTS` | `ImageGallery/ImageGallery-Debug.entitlements`（无 app-sandbox） | `ImageGallery/ImageGallery.entitlements`（含 app-sandbox） |
| `ENABLE_APP_SANDBOX` | `NO` | `YES` |
| `ENABLE_HARDENED_RUNTIME` | `NO` | `YES` |
| `CODE_SIGN_INJECT_BASE_ENTITLEMENTS` | `YES`（注入 `get-task-allow`，否则测试包注入被拒） | `NO` |

规则：

1. **只有 Release 产物需要沙盒与硬化运行时**。`scripts/release-gate.rb` 的 C1/C2 只校验 Release 侧；把这两项在 Debug 打开会立刻让本地测试失效。
2. Safari 扩展 target 两侧都保持 sandbox + hardened runtime，它由 Safari 加载，不参与测试宿主注入。
3. 若将来配置了正式开发团队与描述文件，可以把 Debug 恢复为沙盒 + 硬化运行时、删除 `ImageGallery-Debug.entitlements`，同时把 C1/C2 改回双侧校验。
4. `get-task-allow` 只出现在 Debug 签名里。验证方法：`codesign -d --entitlements - --xml <app>` 应能看到该键。

### 启动即退出的另一种可能：旧 schema 的 SwiftData store

如果应用（非测试宿主）启动后立刻退出，先看 stderr 是否出现：

```
CoreData: error: Cannot use staged migration with an unknown model version.
URL: file:///Users/<user>/Library/Application Support/default.store
```

这说明默认图库的 store 是旧 schema，当前 `ImageGallerySchema` 不接受这种 staged migration。**不要直接删除 store**：先备份 `default.store`（含 `-wal` / `-shm`）再决定是迁移还是重建。单元测试宿主使用内存库（`isUnitTesting()` → `ModelConfiguration(isStoredInMemoryOnly: true)`），不受该问题影响。

## 1.2 runner 起不来时的排查顺序

按报错原文对号入座，不要凭“测试挂了”去改产品代码：

| 报错 | 含义 | 处理 |
|---|---|---|
| `hung before establishing connection`（约 6 分钟后） | 测试会话容器创建被拒，runner 一直等握手 | 检查 `~/Library/Daemon Containers` 是否可写；沙盒化的终端/自动化环境（包括 Agent 会话）里必然失败，换普通终端 |
| `exited with code 0 before establishing connection` | 宿主 app 启动后立刻退出 | 直接运行 `.app/Contents/MacOS/ImageGallery` 看 stderr，先排除 §1.1 的签名与 store 问题 |
| 结果包 `total=0` | 没有测试记录，runner 未执行 | `scripts/summarize-xcresult.py` 会报 `EMPTY`，按上两行排查 |
| `目标应用未进入前台（state=…）` | 隔离根未被 app 接受，app 回落到开发者真实图库并因旧 store 退出 | 见 §1.3：runner 只发 UUID，目录由 app 创建 |
| 编译期 `external macro implementation type 'ObservationMacros...' could not be found` | 宏插件服务器被沙盒拒绝 | 加 `--disable-swift-sandbox`（等价于 `OTHER_SWIFT_FLAGS=-disable-sandbox`），普通终端不要开 |

任何一项失败都用 `--keep` 重跑一次保留现场，再按 §3 与 §7 做定向复跑与归因；不要用“重跑一次就绿”收尾。

## 1.3 UI 测试隔离根的创建权

`ImageGalleryUITests-Runner.app` 自身跑在 `com.iridescent.ImageGalleryUITests.xctrunner` 沙盒里，**它在 app 的容器和真实用户目录下都建不了目录**（`EPERM`）。因此：

- 普通 UI 与性能基线共用 `UITestIsolation`。每例分配一个 UUID，分别通过 `-uitest-storage-root` 和 `-uitest-defaults-suite` 指定目录与偏好域。同一用例重启沿用参数，结束时清理偏好。
- 目录由目标 app 在 `AppRuntimeEnvironment.modelConfiguration()` 里创建，位置固定为 `<自己可见的 Application Support>/ImageGallery/UITestRuns/<UUID>`；
- app 侧 `validTestStorageRoot()` 只接受上述两种基址（真实家目录 / 自己的容器）下的 UUID 子目录，其他路径一律拒绝，所以 Debug 启动参数无法把图库重定向到别处；
- 自动化测试正常退出时由应用删除测试目录。重启后仍需样本的场景保留导入参数。异常退出留下的目录由 `purgeStaleUITestRoots` 在后续启动时清理，阈值为 2 小时。

连续运行两次同一组测试，检查空图库启动、导入数量、偏好初值与退出清理。单元测试从测试包读取视频，从应用资源读取扩展清单，仓库清单另由 Python 合同测试核对。不要让测试宿主遍历桌面上的源码目录。

多屏环境下自动化测试使用主屏幕。导出结果包中的 `audio-light` 和 `audio-dark`，确认截到完整窗口，检查波形、播放按钮、时间与进度条是否清晰且未裁切。仅附件生成成功不足以证明外观正确。

早期实现让 runner 自己 `mkdir`，一旦 Debug 去掉 App Sandbox，这一步就必然失败，表现为每个用例空等 60 秒后报 `has not loaded accessibility`。

## 2. 分层

### 2.1 静态门禁

`scripts/run-static-analysis.py` 统一运行：

- private accessor 跨文件访问 gate。
- 静态门禁以 `--check` 扫描 SwiftUI 中文硬编码。单独运行 `python3 scripts/scans/toolbar-i18n-scan.py` 仅报告候选。
- Localization Catalog 缺失值 gate。

`extension-access` 在静态阶段扫描应用和两个测试目录。宿主内的 ExtensionAccessTests 仅使用临时 Swift 样本，验证合法和非法访问。

旧 `access-scan.py` 基于正则推断 Swift 语义，在已通过编译器与回归的当前代码上仍会产生大量高级别误报，已于 NP-803 移除。访问控制以编译器和 private-accessor gate 为准，其他源码模式使用 `bug-scan.py`。

`scripts/release-gate.rb` 检查 sandbox、hardened runtime、entitlements、Privacy Manifest、公证 CI 入口和 Xcode project 结构。

`bug-scan.py` 仍可用于源码模式扫描，但发布请优先使用上述统一入口，避免漏掉 Catalog 和 private-accessor gate。

### 2.2 `ImageGalleryTests`

单元和集成测试使用 Swift Testing，主要覆盖：

- SwiftData schema、migration policy 与模型默认值。
- `ContentViewModel`、`GridViewModel`、`UserSettings` 状态转移。
- 选择、排序、筛选、搜索、拖放、批处理和缩略图档位策略。
- 导入、托管文件、回收站、恢复日志、缩略图缓存。
- Viewer 缩放、导航、toolbar action 和 inspector presentation。
- 菜单/键盘路由、AX 状态、Copy/Term 和设置可用性。
- 10k/50k fixture 生成器和 Phase 7 性能预算 checker 合同。

不要恢复已删除的 `GridLayoutTests`、`MasonryMathTests`、`ThumbnailLayoutModeTests` 或 `ThumbnailVisibleRegionTests`；这些对应的生产类型已不在当前路径。

### 2.3 `ImageGalleryUITests`

UI 套件使用真实 App 和隔离 fixture，覆盖：

- 导入、选择、上下文菜单、删除/撤销、回收站恢复与清空。
- 相簿、标签、智能文件夹和搜索。
- 桌面式网格选择、键盘焦点和侧边栏 resize 列数稳定性。
- Library/Viewer toolbar 替换、Viewer 按钮/键盘/手势导航和返回定位。
- 设置窗口隔离、菜单命令、外观、本地化和辅助显示状态。
- 视觉基线附件与启动性能指标。

UI 测试用例之间不共享默认库。`BaseUITestCase` 为每个测试生成独立的：

- SwiftData store。
- PhotoStorage 根目录。
- UserDefaults suite。
- 启动参数中的小型照片 fixture。

## 3. 运行定向测试

```bash
# 单个 Swift Testing suite
RUN_ID="selection-$(date +%Y%m%d-%H%M%S)"
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/ContentViewModelSelectionTests \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID.xcresult" \
  test

# 单个 UI test class
RUN_ID="viewer-$(date +%Y%m%d-%H%M%S)"
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest \
  -derivedDataPath "/tmp/ImageGallery-$RUN_ID-DerivedData" \
  -resultBundlePath "/tmp/ImageGallery-$RUN_ID.xcresult" \
  test
```

每次使用独立 `-derivedDataPath` 和 `-resultBundlePath`，防止旧结果或并行 runner 干扰归因。Xcode 要求 result bundle 目标不存在；重跑时使用新名称，不覆盖用于归因的旧 bundle。

这条规则每次运行会留下约 500 MB 的派生数据。**跑完一轮后执行 `scripts/clean-build-caches.sh`（默认干跑，加 `--apply` 才删）**，只保留最新的 1 个目录。不要等到磁盘告警才清理：磁盘紧张时 `xcodebuild` 会以不直观的方式失败，容易把环境问题误判成测试失败。

## 4. 测试隔离规则

1. 不使用生产 `UserDefaults.standard` 作为测试状态。
2. 涉及 `ModelContainer` 或全局缓存的 suite 按需使用 `@Suite(.serialized)`。
3. 清理在测试开始前执行，保证“start clean”。
4. UI 测试只通过 `AppRuntimeEnvironment` 的受限启动参数使用隔离路径。
5. 测试不得删除、重命名或扫描用户默认图库。
6. 测试 fixture 只使用小型生成图片或项目内非用户数据。

## 5. UI 测试稳定性

- 优先查询稳定 AX identifier，不根据坐标或层级序号判断。
- Lazy Grid 只向 AX 发布可见 cell。需要多 cell 交互时先标准化缩略图档位或滚动到目标。
- AppKit 上下文菜单是临时 AX 树。先确认菜单出现，必要时重试一次右键操作，再从照片 cell 的 menu 子树点击，避免和主菜单同名项冲突。
- 窗口标题、`viewerToolbarBack`、`nativePhotoGrid` 等是跨视图状态标记，不依赖 SwiftUI 容器自动生成的 AX 类型。
- 不以“重跑一次通过”直接判定 flaky。至少保留原失败 bundle，在同一环境独立复跑失败用例 3 次，每次使用不同的 `RUN_ID`/产物路径，比较失败点是否漂移，并用代码/AX 证据说明失效假设。同一生产行为重复失败必须修复产品。

## 6. 性能测试

Phase 7 使用可复现的 10k/50k 隔离图库。入口：

```bash
scripts/prepare-phase7-library.sh 10000
scripts/prepare-phase7-library.sh 50000
scripts/record-phase7-launch.sh 50000
scripts/record-phase7-interaction.sh 50000 filter
scripts/record-phase7-memory.sh 50000
```

预算与基线：

- `docs/audit/PHASE7-PERFORMANCE-BASELINE-2026-07-17.md`
- `docs/audit/PHASE7-PERFORMANCE-BUDGET.json`
- `scripts/check-phase7-performance-budget.py`

预算 checker 使用由 fixture 运行产生的三个或更多 aggregate metrics JSON：

```bash
python3 scripts/check-phase7-performance-budget.py \
  docs/audit/PHASE7-PERFORMANCE-BUDGET.json \
  --photo-count 50000 \
  --metrics /path/to/run-1.json /path/to/run-2.json /path/to/run-3.json \
  --check
```

只有同机型/同环境且每个规模至少 3 个有效样本时才使用 `--check` 作为阻断门禁；其他环境仅 advisory。

## 7. 失败归因

1. 先读 result bundle 的具体失败断言。
2. 定向复跑失败用例，判断是确定性回归还是 runner/AX 时序。
3. 确定性产品问题回到拥有该行为的模块修复。
4. 修改测试前先证明原断言依赖了失效的环境、AX 或数据假设。
5. 定向测试通过后重跑所属矩阵；Phase 8 关闭需要同一次最终矩阵生成的 Unit/UI bundle 组合全绿。

## 8. 新增测试

- 纯策略/计算：优先 Swift Testing。
- ViewModel/service 数据安全：使用隔离 ModelContainer 和临时 PhotoStorage。
- 菜单、toolbar、first responder、窗口、真实拖放或 AX：使用 XCUITest。
- 性能：先定义 signpost/aggregate 指标和数据集，再采样。
- 视觉：保留截图附件，同时需要活动窗口人工复核；snapshot 不单独关闭视觉项。
