# 设计系统 2.0 · 正式页面组件迁移

2026-12-17 · NP-1906 · [设计规范](../../../design/design-system.md) · [展示页](../design-gallery/README.md) · [证据索引](../README.md)

检查范围为 Scenes、Features 与 UI/Components。每项结合源码检查和定向回归，实窗图来自隔离测试图库。界面用例只覆盖表内列出的路径，尚未覆盖所有语言、窗口尺寸和外观组合。

| 页面 | 采用与保留 | 实窗验证路径 |
|---|---|---|
| 主图库、侧栏、工具栏 | 分组间距、筛选计数、悬停节奏使用共享参数。网格保留 AppKit 绘制与用户缩略图密度 | 侧栏往返时单元格连续调整，选择多项打开批量详情 |
| 图库列表 | 列表与详情评分沿用同一组图标和交互样式，列表保留 18 × 24 pt 节距及选中行前景。现行 ViewMode 只有网格与列表 | 列表空白处右键。列表表头与批量布局留给 06 |
| 项目、标签、重复素材 | 项目与重复素材共用 OverviewItemButtonStyle，在原位显示悬停、按压边框。标题采用分组字阶，数量采用等宽数字。标签支持原有上下文菜单 | 项目导航、标签创建与搜索共享、选择保留项并移除副本 |
| 搜索、筛选、单项与批量详情 | 搜索建议共用选项底色，关闭控件复用 InspectorCloseButton。筛选保存和不可用条件清理采用共享操作样式。详情与列表保留各自命中宽度 | 搜索建议、长标签展开、短窗滚动后保存入口、单项与批量详情 |
| 查看器、媒体播放 | 图片进度和重试使用语义文字色与主操作。音视频错误区复用居中操作组，静音命中区 24 pt。保留画布上的白色方向箭头、44 pt 播放按钮及系统滑块 | 缩放、音频播放、视频失败重试及空格重试 |
| 设置、安装与健康检查 | 保留 05 的 18 pt 可缩放页标题和 14 pt 标题间距。安装步骤与健康检查重试使用统一主操作 | 四页切换、安装步骤可达、只读健康扫描 |
| 消息、弹窗与空状态 | 关闭、清除历史和重试操作复用控件，历史记录层级使用间距规范。保留弹窗底部按钮组居中 | 打开消息及清除历史，项目与标签空状态 |
| 文档与标注 | Markdown 正文 14 pt 段距、代码等宽字体、画布工具和颜色样本独立保留 | Markdown 打开与返回已验证，标注保存本轮仅检查源码 |

## 回归保护

在项目根目录运行 `python3 -m unittest scripts.tests.test_static_scan_contracts scripts.tests.test_native_grid_surface_contracts`。新增检查在页面和共享组件中定位直接使用系统描边按钮、默认文字色、硬编码动画以及已有标准值的局部间距。诊断包含文件、行号和类别。检查只覆盖指定写法，界面仍需实窗复核。

## 实窗复核

- 图库与导航 · [浅色](07-aqua.png) · [深色](08-dark-aqua.png) · [列表](list.png) · [最近删除](06-recently-deleted.png)
- 组织与搜索 · [项目](albums.png) · [标签](tag-content.png) · [重复素材](duplicate-candidates.png) · [搜索建议](search.png)
- 筛选 · [多选](filter-multiple.png) · [英文浅色](filter-en.png) · [繁中深色](filter-zh-Hant.png)
- 播放器 · [紧凑音频](compact-audio.png) · [紧凑视频](compact-video.png) · [失败与重试](playback-retry.png)

首轮截图中，标签名 `SampleTag` 被提前截断。标签列最小宽度由 118 pt 增至 152 pt，为数量保留固有宽度。播放失败提示原先铺满画布，现限制在 520 pt 内并居中。两条路径均加入尺寸断言，文字显示和构图另看截图。

各轮累计通过 69 项单元测试、29 项去重界面测试。Release 构建通过，已检查未包含 Design Gallery。全局验收仍需补齐标注保存、不同窗口宽度和辅助功能组合，随后进入 06 列表与批量操作。

## 复跑范围

在仓库根目录运行以下命令可复跑各轮去重后的用例。界面用例使用隔离数据，播放器键盘测试需开启键盘导航。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryTests/DesignTokensP5Tests \
  -only-testing:ImageGalleryTests/PhotoInfoInspectorPresentationTests \
  -only-testing:ImageGalleryTests/PhotoColorLabelPresentationTests \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryTests/FeedbackPresentationTests \
  -only-testing:ImageGalleryTests/ToolbarMagnetismTests \
  -only-testing:ImageGalleryTests/ViewerToolbarActionsTests \
  -only-testing:ImageGalleryTests/ToolbarSearchFieldCoordinatorTests \
  -only-testing:ImageGalleryTests/LibraryEmptyStatePresentationTests \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_browserInstallationDialogKeepsActionsAccessible \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_libraryHealthCheckPresentsReadOnlyScanFlow \
  -only-testing:ImageGalleryUITests/SearchSuggestionTest \
  -only-testing:ImageGalleryUITests/ShortWindowFilterUITest/test_filterFooterStaysVisibleAndClickableWhileScrolling \
  -only-testing:ImageGalleryUITests/FilterPanelUITest/test_mediaKindsFitOneRowAndSupportMultipleChoices \
  -only-testing:ImageGalleryUITests/TagTest/test_tagOverviewToolbarSearchAndNavigation \
  -only-testing:ImageGalleryUITests/TagTest/test_longTagListsExpandInFilterAndPhotoInspector \
  -only-testing:ImageGalleryUITests/FolderTest/test_projectOverviewUsesSidebarSearchAndSharedToolbar \
  -only-testing:ImageGalleryUITests/DuplicateReviewUITest/test_reviewChooseKeeperAndMoveOtherCopiesToRecentlyDeleted \
  -only-testing:ImageGalleryUITests/AudioPlaybackUITest/test_audioOpensAndPlaysInViewer \
  -only-testing:ImageGalleryUITests/VideoPlaybackUITest/test_videoPlaybackFailureAndRetry \
  -only-testing:ImageGalleryUITests/PlaybackRecoveryKeyboardTests \
  -only-testing:ImageGalleryUITests/ImportTest/test_importMessageCanBeOpenedAndCleared \
  -only-testing:ImageGalleryUITests/ImportTest/test_listContextMenuOpensFromEmptyPartOfPhotoColumn \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable \
  -only-testing:ImageGalleryUITests/BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_sidebarVisibilityContinuouslyResizesPhotoCell \
  -only-testing:ImageGalleryUITests/CompactAudioPlaybackUITest \
  -only-testing:ImageGalleryUITests/CompactVideoPlaybackUITest \
  -only-testing:ImageGalleryUITests/MultiAlbumUITest \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_viewModeRoundTripPreservesViewerReturnAnchor \
  -only-testing:ImageGalleryUITests/VisualBaselineScreenshotTest \
  -only-testing:ImageGalleryUITests/ViewerVisualBaselineScreenshotTest \
  -only-testing:ImageGalleryUITests/MarkdownTransitionUITest \
  -only-testing:ImageGalleryUITests/PlaybackExternalKeyboardTests \
  -only-testing:ImageGalleryUITests/LocalizedFilterPanelUITest \
  -only-testing:ImageGalleryUITests/Phase6AppearanceBaselineTest
```
