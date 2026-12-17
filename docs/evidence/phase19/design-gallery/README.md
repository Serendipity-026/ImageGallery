# 设计系统 2.0 · 开发组件展示页

2026-12-17 · [实施规范](../../../design/design-system.md) · [返回证据索引](../README.md)

从项目根目录运行以下命令。前两条分别启动独立 Debug 窗口，最后一条构建 Release 并检查主可执行文件中的展示入口标识。

```sh
./scripts/design_gallery.sh
./scripts/design_gallery.sh dark
./scripts/design_gallery.sh --verify-release
```

展示页在图库初始化前单独启动，样例仅存在内存中。备份、恢复、加载和错误均为演示。窄版压缩内容宽度，增强对比度在进程内模拟。语言切换用于样例文案，开发工具栏保留中文。

| 窗口 | 检查内容 |
|---|---|
| [浅色](gallery-light.png) | 色板、字阶、导航选中、编辑框、只读值和三种操作 |
| [深色](gallery-dark.png) | 评分、色标、标签选中和取消弹窗后的状态 |
| [增强对比度](gallery-contrast.png) | 深色窄版、按钮边框与错误提示 |
| [英文](gallery-english.png) · [繁体中文](gallery-traditional.png) | 同一窄版布局下的筛选标题与操作文案 |

## 输入与编辑

| 场景 | 实窗检查 |
|---|---|
| [焦点](gallery-focus.png) · [禁用](gallery-disabled.png) | 暖棕描边、只读值、禁用状态 |
| [失焦后的错误](gallery-invalid.png) | Tab 离开模板后错误保留，Shift-Tab 返回并全选替换后清除 |
| [非法模板](design-rename-invalid.png) · [修正后](design-rename.png) | 正式批量重命名窗口，检查提示、预览和应用按钮 |
| [搜索空结果](design-search.png) | 原生搜索框，保留系统输入法提示浮标 |

覆盖 8 处正式 SwiftUI 输入、原生搜索框及 2 个开发样例。相册文件夹管理的新增与行内编辑已接入，尚未做该页面的独立界面回归。

## 弹层与反馈

| 实窗记录 | 检查内容 |
|---|---|
| [短确认](gallery-dialog.png) · [新建标签](design-create-tag.png) | 确认与取消分级，工作区浮层初始输入焦点 |
| [长操作](design-long.png) · [滚动表单](design-scroll.png) | 长按钮纵向逐项居中，滚动时底部操作保持可用 |
| [移到回收站](design-delete.png) | 标题说明操作范围，正文给出恢复期限。回车不会默认删除，Esc 取消保留选中素材 |
| [进度](gallery-progress.png) · [存储错误](gallery-contrast.png) · [恢复结果](gallery-recovered.png) | 窄版允许取消、关闭和重试，恢复成功后回到空状态 |

开发展示页可从“创建备份”查看进度并取消，从“恢复备份”查看模拟的存储错误。重试由演示状态驱动，成功提示约 2.5 秒后消失。测试没有执行真实备份恢复。正式流程另测消息历史清除、撤销删除、只读健康扫描和媒体丢失后的恢复入口。

### 底部操作居中 · 2026-12-17

[照片改名](design-rename-one.png)与短确认按按钮组的外接边界居中。长文案在 320 pt 窗口内换成纵向，逐项居中。图库健康检查将说明放在按钮上方。独立复跑 10 项界面测试全部通过，覆盖下方命令中的展示页、长操作、滚动表单、批量改名、删除取消、标签创建、连续导入确认、健康检查、照片改名，以及 FormDialogUITest 的 test_shortcutsDialogOpensAndClosesWithEscape。删除确认和健康检查测量按钮组中心，两种长文案夹具逐项测量，允许偏差 2 pt。

### 弹层与反馈复跑

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryTests/ToastInfoTests \
  -only-testing:ImageGalleryTests/ContentViewModelToastQueueTests \
  -only-testing:ImageGalleryTests/EmptyStateTests \
  -only-testing:ImageGalleryTests/LibraryEmptyStatePresentationTests \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/DialogLayoutUITest \
  -only-testing:ImageGalleryUITests/FormDialogLayoutUITest \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_resetConfirmationCanBeCancelledWithoutApplyingPreferences \
  -only-testing:ImageGalleryUITests/RecycleBinTest/test_deleteConfirmationEscapeKeepsPhoto \
  -only-testing:ImageGalleryUITests/ImportTest/test_importMessageCanBeOpenedAndCleared \
  -only-testing:ImageGalleryUITests/SearchSuggestionTest \
  -only-testing:ImageGalleryUITests/WebImageDialogUITest \
  -only-testing:ImageGalleryUITests/TagTest/test_newTagFileMenu_opensCreateAlert \
  -only-testing:ImageGalleryUITests/MissingVideoUITest/test_missingVideoShowsRecoverableError \
  -only-testing:ImageGalleryTests/FeedbackPresentationTests \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_libraryHealthCheckPresentsReadOnlyScanFlow \
  -only-testing:ImageGalleryUITests/ImportTest/test_photoRenameDialogSupportsKeyboardConfirmation \
  -only-testing:ImageGalleryUITests/UndoTest/test_undoAfterDelete
```

通过 65 项单元测试、14 项界面测试和 Release 开发入口检查。增强对比度使用进程内模拟，系统辅助功能设置未改动。

## 输入与编辑复跑

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryTests/BatchRenameTemplateTests \
  -only-testing:ImageGalleryTests/PhotoNoteEditingTests \
  -only-testing:ImageGalleryTests/MainWindowKeyboardFocusPolicyTests \
  -only-testing:ImageGalleryTests/KeyboardShortcutRoutingTests \
  -only-testing:ImageGalleryUITests/SearchTest \
  -only-testing:ImageGalleryUITests/SearchSuggestionTest \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_smartFolderFormHasTitleAndCreatesFromFilter \
  -only-testing:ImageGalleryUITests/VideoPlaybackUITest/test_videoInspectorNoteDoesNotStartPlayback \
  -only-testing:ImageGalleryUITests/AudioPlaybackUITest/test_audioInspectorNoteDoesNotStartPlayback \
  -only-testing:ImageGalleryUITests/ImportTest/test_photoRenameDialogSupportsKeyboardConfirmation \
  -only-testing:ImageGalleryUITests/TagTest/test_newTagFileMenu_opensCreateAlert
```

输入与编辑分两次定向运行，去重后通过 56 项单元测试与 11 项界面测试。覆盖焦点往返、全选替换、模板纠错、Esc 取消、搜索建议、音视频备注与播放快捷键隔离。Release 构建与开发入口标识检查通过。首轮设置导航与取消重置另行通过，未计入本轮。

后续复核系统增强对比度、减少动态效果与长文案。第 1 批仍需补齐 06 列表与批量整理。

## 交互与动效

在展示页切换“减少动态效果”，比较导航选中、按压、输入框焦点和反馈条。开关只作用于该展示窗口。正式查看器另用隔离的启动参数测试。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -configuration Debug -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests \
  -only-testing:ImageGalleryTests/PhotoViewerSharedTransitionGeometryTests \
  -only-testing:ImageGalleryTests/PhotoViewerSharedTransitionStateTests \
  -only-testing:ImageGalleryTests/ToolbarMagnetismTests \
  -only-testing:ImageGalleryTests/SidebarStyleTests \
  -only-testing:ImageGalleryUITests/SharedTransitionUITest \
  -only-testing:ImageGalleryUITests/ReducedMotionTransitionUITest \
  -only-testing:ImageGalleryUITests/MarkdownTransitionUITest \
  -only-testing:ImageGalleryUITests/FilterPanelUITest/test_filterPanelFiltersThenClosesWithEscapeAndCloseButton \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest \
  -only-testing:ImageGalleryUITests/SearchTest/test_commandF_focusesToolbarSearchField \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_viewerReturnPreservesThumbnailFrame \
  -only-testing:ImageGalleryUITests/SidebarGridResizeTest/test_sidebarVisibilityContinuouslyResizesPhotoCell \
  -only-testing:ImageGalleryUITests/BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer
```

2026-12-17 首次运行在启用自动化模式时超时。复跑通过 43 项单元测试与 10 项界面测试，Release 构建及展示入口排除检查通过。标准模式验证双击、Return、Markdown 往返及侧栏开合，图片返回位置与尺寸允许偏差 1 pt。减少动态效果时重复两轮查看器与筛选面板往返，检查无飞行帧及缩略图中心偏差不超过 2 pt。此处验证状态和几何，实际帧率、手势中断和系统偏好切换中的录屏对照留待 NP-1910。
