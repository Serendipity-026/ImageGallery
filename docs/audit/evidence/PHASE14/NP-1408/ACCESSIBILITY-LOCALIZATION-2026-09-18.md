# NP-1408 辅助功能与三语言验收

> 日期：2026-09-18
>
> 范围：首轮代码审计与自动化门禁

## 已完成

- `localization-catalog-audit.py`：生产环境引用的英文、简体中文、繁体中文值缺失数为 **0**。
- 查看器胶片带拖动预览提示已从硬编码简体中文收口为
  `a11yViewerFilmstripPreview(current:total:)`：视觉文本与 VoiceOver 标签共用同一条本地化、含当前位置与总数的文案。
- `AccessibilityMetadataTests` 新增胶片带位置/总数断言；最小范围 Debug macOS XCTest 已通过。
- 目标编译与测试确认：`ImageGalleryTests/AccessibilityMetadataTests`，0 failures。
- `ImmersiveViewTest/test_viewerReplacesLibraryToolbar`：通过。回归确认 Viewer 返回图库后，工具栏只保留浏览动作；批量收藏、分享和删除不会以常驻按钮重新出现，而是继续遵循 NP-1403 的右键菜单与应用菜单路径。
- `LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused`：通过。通用、图库与查看三类设置的主操作和恢复入口可在各自分区中稳定访问。
- `Phase6AppearanceBaselineTest/test_captureAppearanceAndAccessibilityMatrix`：通过。浅色、深色、高对比度和减少动态效果的状态与核心浏览/查看器路径均可通过自动化检查。
- `Phase6LocalizationSmokeTest/test_mainSceneAndCommandsLaunchInEverySupportedLanguage`：通过。英文、简体中文和繁体中文均能启动主界面，并呈现对应的文件菜单、空状态和导入动作。
- `ViewerAndSettingsLocalizationTest/test_viewerAndViewingSettingsUseTheSelectedLanguage`：通过。三次隔离启动验证 Viewer 的返回与详情控件，以及 Settings“查看”页的胶片带开关和密度控件均呈现英文、简体中文、繁体中文的正确标签；同时验证标准 `⌘,` 设置入口无需依赖系统菜单标题。
- 键盘与上下文菜单基线：`GridDesktopInteractionTest/test_gridMatchesDesktopSelectionAndKeyboardConventions`、`ImportTest/test_photoContextMenuExposesSharedActionsAndFavoriteState`、`ImmersiveViewTest/test_immersiveNavigation_arrowsAndDismiss` 联跑通过（3/3）。覆盖网格方向键焦点状态、所选照片的右键菜单，以及 Viewer 的左右切换与返回锚点。
- 辅助功能状态与反馈合同：`NativePhotoCellAccessibilityTests`、`AccessibilityMetadataTests`、`ToastInfoTests`、`LibraryHealthServiceTests` 联跑通过（33/33）。覆盖选择/键盘焦点/悬停/禁用的独立语义与高对比度外观、Viewer 切图文案、Toast 异步反馈，以及健康检查完成与修复结果。
- 本轮源码巡检：未发现将中文文本直接写入 `.accessibilityLabel`、`.accessibilityHint` 或 `.accessibilityValue` 的生产调用；胶片带及其设置控件均通过本地化键读取。系统 AX 树桥接在本机连续超时，故以资源目录审计和自动化 UI 回归作为可重复证据；真实 VoiceOver 阅读顺序仍需人工验收。
- 环境限制复核：系统界面桥接已在三个独立尝试中超时并自动重置，无法读取真实 AX 树；这不影响上述自动化结果，但阻止完成 VoiceOver 的实际阅读顺序、重复标签和异步播报听读验收。
- 实机 AX 复核（简体中文）：改用 macOS `System Events` 辅助功能服务读取 Debug 实例。图库搜索字段暴露“搜索”及完整语法帮助；“网格”“排序”菜单按钮名称和说明均明确且互不重复。设置分类按钮“通用 / 图库 / 查看”可读；通用页的语言、外观、图库显示方式及查看页的“默认显示胶片带”“胶片带密度”均包含标题与说明，无空标签。此检查确认 AX 树可被 VoiceOver 消费；实际语音听读仍需在启用 VoiceOver 的环境完成。
- VoiceOver 尝试：已在授权后临时开启 VoiceOver、关闭首次引导并向 ImageGallery 发送标准导航键；VoiceOver 使用独立光标且不会把当前朗读文本或焦点回写到可自动读取的 AX 属性，自动化接口也不提供语音输出。因此无法从本环境证实实际听到的串或完整读序。验收后已通过同一系统快捷键切回，并关闭 Debug 实例。
- VoiceOver 日志复核：筛选该次操作期间的 VoiceOver 与 Quickstart 系统日志，只得到音频路由状态，未记录 ImageGallery 焦点、朗读内容或播报事件；系统日志不能替代人工听读验收。
- 实机 AX 路径复核（简体中文，Debug）：从“全部照片”打开照片后，单元同时暴露文件名、尺寸、选中/收藏/评分状态与多选帮助；查看器标题从 `1 / 745` 连续更新到 `2 / 745`，上一张、下一张、返回图库、缩放、分享、收藏、旋转、详情和更多操作均有不同名称。详情面板包含标题、文件名、备注、拍摄时间、标签、相簿、评分、收藏、路径与“在 Finder 中显示”；关闭详情并返回后，原网格位置和选中单元可恢复，工具栏也回到图库语义。
- 本轮通过当前辅助功能树验证了控件名称、状态和值；自动化接口仍不能读取 VoiceOver 实际音频或独立 VoiceOver 光标，因此这不是实际听读文本的替代证据。
- 实机语言控件复核（简体中文，Debug）：通用设置中的语言选择器可读为“语言 / Language”，并说明“保存后在下次启动时生效”；菜单项目为“简体中文 / 繁體中文 / English”，当前值会即时暴露。复核中曾临时选择 English，随后在未重启进程前恢复为简体中文；未修改照片数据，未将语言变更留给后续启动。
- 三语言重启复核（2026-10-02，Debug）：分别以 English、繁體中文和简体中文重新启动主图库与设置页。英文的导航、工具栏和设置分类均显示为对应英文；繁体主图库曾发现工具栏“筛選”及搜索语法中的简体混用，现已改为“篩選”和“搜尋語法: #標籤 / @資料夾 / rating:>=N (評分≥N) / 一般文字多個 token 以空白分隔並以 AND 組合”，并在重启后的 AX 树中验证。最后一次启动已恢复为简体中文；用户创建的相簿名称未作语言转换。
- 本轮构建说明：本地化资源的编译与复制完成，但完整 Debug 构建被环境内 `swift-plugin-server` 的宏响应损坏阻断，报错覆盖 `Observation` 与 `Preview` 宏实现，和本次字符串目录改动无关。静态门禁及 `git diff --check` 均通过；需在宏服务恢复后补一次完整构建。

## 后续验收顺序

1. 在启用 VoiceOver 的环境中，按照 [`VOICEOVER-MANUAL-CHECKLIST-2026-09-18.md`](VOICEOVER-MANUAL-CHECKLIST-2026-09-18.md) 复核照片选择、查看器切换、筛选、回收站和健康检查的阅读顺序、状态变化与异步播报。
2. 对全部照片、相簿、标签、最近删除、Viewer/Inspector 与 Settings 三页留存英文、简体中文、繁体中文的 AX 树或等价听读记录，检查空标签、重复标签和文本截断。
3. 以键盘逐项复核焦点顺序、禁用态与上下文菜单的可达性；Aqua/Dark Aqua、Increase Contrast 与 Reduce Motion 的自动化矩阵已通过。
