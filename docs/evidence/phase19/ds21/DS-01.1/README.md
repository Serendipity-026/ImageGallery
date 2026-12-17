# DS-01.1 · 表面色与材质盘点

2026-12-17 · [主计划](../../../../plans/master-plan.md#ds21) · [规范](../../../../design/design-system.md) · [阶段索引](../../README.md)

应用基础版本 9437e025，macOS 27.3 arm64。本次使用 Debug 正式应用场景，各外观独立启动，固定简中和三张相同的测试图片。主窗口 1470 × 923 pt，设置 820 × 600 pt。以同一窗口截图比较，不包含桌面。未替换任何色值。以下为源码 sRGB 近似值和指定透明度，系统合成结果以截图为准。

| 区域 | 明暗实窗 | 观察与实际来源 |
|---|---|---|
| 主图库 | [浅](surface-library-light.png) · [深](surface-library-dark.png) | [原生网格](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativePhotosCollectionGrid.swift)背景透明，露出 L1。首项选中，文件名[遮罩](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItemSupport.swift)从透明渐变到黑色 62% |
| 双面板 | [浅](surface-panels-light.png) · [深](surface-panels-dark.png) | [左侧栏](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainSplitView.swift)及[右筛选](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainWindowView+Presentation.swift)使用 L2，系统分隔色划界。外壳绘制 chrome，内部另一次填充限于激活筛选后的固定操作区（DS-01.2 复核更正） |
| 查看器 | [浅](surface-viewer-light.png) · [深](surface-viewer-dark.png) | [查看器与图库共用 L1](../../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/PhotosMainContent/PhotosMainContentView.swift)。[翻页箭头](../../../../../ImageGallery/Features/PhotoViewer/Views/Navigation/PhotoNavigationOverlay.swift)白色 96%，黑色底片默认 46%、强调 64%，增强对比时底片 72% / 86% |
| 设置 | [浅](surface-settings-light.png) · [深](surface-settings-dark.png) | 正文使用 L1。[侧栏](../../../../../ImageGallery/Scenes/Settings/Views/SettingsSidebar.swift)普通模式单独用 #EFEEE9 / #222221，浅色选中叠加品牌色 21%，增强对比度回到 chrome。[分段控件](../../../../../ImageGallery/Scenes/Settings/Views/SettingsSegmentedControl.swift)底色与描边使用主文字色 3.5% / 14% |
| 批量重命名 | [浅](surface-dialog-light.png) · [深](surface-dialog-dark.png) | [表单容器](../../../../../ImageGallery/UI/Components/Dialogs/AppDialog.swift)正文使用 L1，底部居中操作区使用 L2。[输入框](../../../../../ImageGallery/UI/Components/FormField.swift)填充 L1，靠焦点线区分。窗口遮暗和投影由系统 sheet 合成 |

## 六层映射

- L0 窗口底层由宿主管理。[Surface.canvas](../../../../../ImageGallery/UI/DesignTokens/Colors/Base+Surface.swift)实际别名为 chrome，不能按名称推断为作品背景。
- L1 [内容底色](../../../../../ImageGallery/UI/DesignTokens/Colors/ContentCanvasPalette.swift)不透明。浅色 #F5F5F3，深色 #242423。增强对比度为 #E6E6E4 与 #171716。
- L2 [工作区底色](../../../../../ImageGallery/UI/DesignTokens/Colors/ChromePalette.swift)不透明。浅色 #FBFBFA，深色 #2E2E2D。增强对比度为 #FFFFFE 与 #3B3B3A。
- L3 [控件表面](../../../../../ImageGallery/UI/DesignTokens/Colors/Base+Surface.swift)复用底层色，悬停和按压叠加主文字色 6% / 10%，选中叠加品牌色 10% / 12%，强选中 13% / 16%。主次前景见 [InkPalette](../../../../../ImageGallery/UI/DesignTokens/Colors/InkPalette.swift)。
- L4 [反馈浮层](../../../../../ImageGallery/UI/Components/Feedback/FeedbackSurface.swift)用 regularMaterial，减少透明度或增强对比时回退到不透明 chrome。错误色叠加 6%。此项按源码核对，未实测系统材质切换。
- L5 原生 sheet 内复用 L1 和 L2。系统遮罩没有应用固定透明度。工作区搜索面板的 12% 黑色遮罩只属于该面板。

## 下一项实验

DS-01.2 以本组同场景图为 A，比较保留设置侧栏独立色和统一到 chrome 的两个方案。[后续复核](../DS-01.2/README.md)保留固定操作区底色并检查短窗滚动。固定作品、偏好及选择，不以增加底色种类为目标。

## 实窗复跑

首次复现时，图库有选中项会先消费 Esc，导致明暗两组的筛选面板都未关闭。通过窗口内的 [FilterInspectorPresentedKey](../../../../../ImageGallery/Scenes/MainWindow/Root/Input/MainWindowGridInputModifiers.swift) 将筛选可见状态交给网格按键处理器。面板存在时让其处理取消操作。两种外观均已验证一次 Esc 关闭筛选且保留选中项，原筛选清除与关闭测试也通过。此次记录包含该修正。

在仓库根运行[配对窗口测试](../../../../../ImageGalleryUITests/Regression/DesignSurfaceUITest.swift)。使用隔离图库和已开启的键盘导航。仅导出名称以 surface- 开头的窗口附件。系统增强对比度、减少透明度和动态中间帧另行复核。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/LightDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/DarkDesignSurfaceUITest \
  -only-testing:ImageGalleryUITests/FilterPanelUITest/test_filterPanelFiltersThenClosesWithEscapeAndCloseButton
```
