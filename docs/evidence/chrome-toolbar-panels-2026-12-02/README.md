# 工具栏、设置、内嵌面板与文档转场证据（2026-12-02）

## 范围

在自绘侧栏与主题令牌基础上，本轮完成 7 项界面/交互改造。所有改动均在工作树，未提交；HEAD 仍为 `612be86a`，工作树同时包含另一并发改造的 WIP。

1. 顶栏工具项合并以减少总宽度。
2. 设置右栏分组内选项之间增加 1pt 分割线。
3. 设置左栏首行上移，去掉交通灯与首行之间过大的空白。
4. 筛选、批量详情、查看器详情从悬浮卡片改为贴右内嵌栏。
5. 所有现存缩放滑杆统一为 `ChromeSlider`（3pt 滑轨 + 12pt 圆点，不使用系统蓝色）。
6. 文档双击进入查看器时复用图片的共享元素转场；反向返回时飞回网格缩略图。
7. 排查返回按钮“需要点几次”的问题。

## 实现

### 1. 工具栏合并

- `ImageGallery/UI/Components/ToolbarIconStyle.swift`：图标 14→13pt、canvas 16→15pt、控件 28×28pt、hover 圆角 7→6pt。仅缩小控件并不能缩窄工具栏，因为 macOS 仍为每个 `ToolbarItem` 保留 36pt 系统槽位。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView+Toolbar.swift`：
  - import/export/delete/messages 合并到 `PhotosToolbarGroupItem(id: "library.primaryActions")` 内的一个 `PhotosToolbarCluster`。
  - 选中信息与更多合并到 `library.selectionActions`。
  - 消息按钮抽成 `messagesToolbarButton`，消息项成为单 item 集群。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbar.swift`：viewMode/filter/sort 合并为 `library.browseControls`；缩放缓 HStack 间距 3→2，滑轨宽 80→64pt。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift:164`：toolbar identifier 从 `imageGallery.mainToolbar.v4` 升为 `v5`，避免旧 NSToolbar customization 回放已不存在的 item。
- 结果：右侧动作簇总宽从约 484pt 降到 412pt（约少 72pt，15%）；系统槽之间的固定空隙消失。AX 位置：主动作组 (1004,40 112×52)，浏览组 (1116,40 84×52)，缩放缓 (1200,40 124×52)，选中组 (1324,40 56×52)，搜索 (1380,40 36×52)。
- 同步更新 `scripts/tests/test_static_scan_contracts.py` 中三条工具栏结构契约：从“每一项必须是独立 ToolbarItem”改为“共享 primary-actions / selection-actions 槽位，但每个控件保留 identifier、顺序与禁用语义”，并禁止退回旧的独立 item。

### 2. 设置右栏分割线

- `ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift`：`SettingsRow` 新增 `showsDivider: Bool = false`，在行底部画 1pt `Surface.separator`，位置按 `SettingsLayoutMetrics.rowSpacing / 2` 居中，`accessibilityHidden`。
- 已为多行分组启用：语言、图库显示方式、数据位置、Chromium 文件夹；查看页缩略图大小、图片间距、胶片带可见、启动聚焦、胶片带密度。每组最后一行不画线，避免和分组间距叠加。

### 3. 设置左栏上移

- `ImageGallery/Scenes/Settings/Views/SettingsView+Body.swift`：`SettingsLayoutMetrics.sidebarTopInset` 44→16pt。设置窗口保留原生 traffic lights，首行“通用”的 AX y 从 271 变为 243，视觉上不再出现一段空白。

### 4. 内嵌面板

- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView+Presentation.swift`：筛选栏去掉圆角、material、描边、阴影和 `padding`，改为 `Surface.chrome` 背景 + leading 1pt `Surface.separator` + `PhotoInfoInspectorMetrics.idealWidth`；批量详情同样改为 chrome + leading separator。
- `ImageGallery/UI/Components/FilterPanelView.swift`：`isSidebar == true` 时使用内容区内边距，不再套用 popover padding。
- `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Inspector.swift`：查看器详情去掉悬浮卡片样式，改为贴右内嵌栏，全高、chrome 背景、leading 分割线。
- `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift` 与 `PhotosMainWindowView.swift`：移除 `PhotoInfoInspectorPanelHost` 的挂载。该 NSPanel 宿主文件不再有调用点。批量详情也不再走窄窗口浮动兜底。
- 结果：筛选、批量信息、查看器详情均为同高贴边抽屉，AX 分别暴露 `libraryFilterInspector`、`batchPhotoInfoInspector`、`photoInfoInspector`。

### 5. 滑轨控件

- `ImageGallery/UI/Components/ChromeSlider.swift`：保留 `AXSlider` 语义、键盘、焦点环和禁用态；active track/thumb 使用 `InkPalette.primary`，inactive track 为 secondary 42% 不透明度。
- `ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift`：缩略图间距、照片圆角两处原生 `Slider` 改为 `ChromeSlider`（宽 220pt），identifier 保持 `settingsThumbnailSpacingSlider` / `settingsThumbnailCornerRadiusSlider`。
- `NativePhotosToolbar.swift`：工具栏缩放缓已使用 `ChromeSlider`，identifier 保持 `libraryThumbnailZoomSlider`。
- 生产代码中除 `ChromeSlider` 内部用于辅助功能的 `Slider` 表示外，已无原生 `Slider`。

### 6. 文档共享元素转场

- 新增 `ImageGallery/Features/PhotoViewer/Views/Detail/DocumentViewerTransitionDestination.swift`：测量文档纸面在屏幕上的矩形并发布为转场终点。
- `DocumentPaperPage.swift` 增加可选 `photoID`，在纸面 overlay 中挂终点测量器；`DocumentCanvas.swift`、`MarkdownPaperView.swift`、`PDFDocumentCanvas.swift` 透传 photoID。PDF 用列宽和页面宽高比估算第一页纸面矩形。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView+SharedTransition.swift`：
  - `openPhoto` 只把 video/audio/web 等排除在共享转场外，`.document` 放行。
  - 文档飞行结束后不等永远为 nil 的 destinationImage，直接揭示实时页面并用 0.10s 短交叉淡出移走缩略图，减少 Quick Look 与 app 内排版不一致造成的文字重影。
  - 返回时沿用反向飞行，用网格缩略图作为飞行图飞回原 cell。
- 已验证 Markdown 与 PDF 的双击进入、反向返回；真实库中没有 docx 样本，Quick Look 通用文档路径未单独实机验证，但走同一个 `DocumentPaperPage` 终点测量。

### 7. 返回按钮

- 原先查看器/批量详情的详情面板是独立 `NSPanel`，可能成为 key window，使第一次点击只激活主窗口。本轮删除该宿主后，返回链路为：`viewerToolbarBack` → `dismiss` token → `PhotoDetailView` 的 `onChange(of: commandTokens.dismiss)` → `onDismiss` → `exitViewer`。
- 实测：图片查看器连续 6 次打开/返回、详情面板打开时连续 3 次返回、Markdown 文档连续 3 次打开/返回，均为单次点击即返回。测试过程中曾出现双击不打开、点击变多选，定位为本机合成输入残留 Shift 修饰键，清空后恢复，与本轮代码无关。
- 结论：当前构建无法复现“需要点几次”，最可能的 NSPanel 失焦路径已随内嵌改造移除；未额外改动 dismiss 路由。

## 截图

主窗口截图来自 1400×860pt @2x（2800×1720 px），设置窗口来自 820×600pt @2x（1640×1200 px）。主窗口使用 3 张合成渐变图 fixture，不含个人照片。

| 主窗口（深色） | 主窗口（浅色） |
| --- | --- |
| ![主窗口深色](main-dark.png) | ![主窗口浅色](main-light.png) |

| 主窗口（浅色·失焦） | 设置（深色） |
| --- | --- |
| ![主窗口浅色失焦](main-light-inactive.png) | ![设置深色](settings-dark.png) |

| 设置（浅色） | 筛选内嵌栏（浅色） |
| --- | --- |
| ![设置浅色](settings-light.png) | ![筛选内嵌](filter-light.png) |

| 查看器详情内嵌（浅色） | 批量详情内嵌（浅色） |
| --- | --- |
| ![查看器详情内嵌](viewer-inspector-light.png) | ![批量详情内嵌](batch-inspector-light.png) |

| 工具栏缩放滑轨（深色） | 工具栏缩放滑轨（浅色） |
| --- | --- |
| ![缩放滑轨深色](zoom-slider-dark.png) | ![缩放滑轨浅色](zoom-slider-light.png) |

像素核对：深色主窗口/设置侧栏与工具栏 (46,46,45)、画布 (36,36,35)；浅色侧栏与工具栏 (251,251,250)、画布 (245,245,243)。

## 验证

- 构建：`xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-launch-dd OTHER_SWIFT_FLAGS='-disable-sandbox' build-for-testing`，`TEST BUILD SUCCEEDED`。
- UI 测试：以下 6 项全部通过。
  - `SidebarGridResizeTest/test_thumbnailZoomButtonsMoveBetweenPresets`（5.6s）
  - `SidebarGridResizeTest/test_sidebarToolbarButtonTogglesSidebar`（22.6s）
  - `ImmersiveViewTest/test_sidebarToggleWorksInViewer`（10.9s）
  - `ImmersiveViewTest/test_viewerInheritsHiddenLibrarySidebar`（11.2s）
  - `NativeCommandMenuTest/test_standardSidebarShortcutTogglesSidebar`（5.7s）
  - `SettingsWindowIsolationTest/test_settingsRemainsIsolatedWhenMainWindowClosesAndReopens`（16.7s）
- 单测：本构建的全量重跑在 `ChromiumHostInstallerTests.extensionIdentifier_withAKeyIgnoresTheFolder` 调用 `FileManager.copyItem` 复制仓库内 `BrowserExtensions/Chrome` 时阻塞在 `open` 系统调用（采样堆栈确认），属本机测试宿主的 Desktop/TCC 环境问题；此前同一分支全量基线为 1217 tests / 146 suites，1215 通过，仅 2 个另一并发改造的 ThumbnailSizingPolicy 断言失败。本轮未新增/修改单测。
- 门禁：`python3 scripts/run-static-analysis.py`、`ruby scripts/release-gate.rb`、`python3 -m unittest discover -s scripts/tests -p 'test_*.py'`、`python3 scripts/check-docs-links.py --quiet`、`git diff --check` 全部通过。
- AX 验证：合并后的工具栏保留各按钮原 identifier（`libraryToolbarImport`、`libraryToolbarExport`、`libraryToolbarDelete`、`importMessagesButton`、`libraryToolbarFilter`、`libraryToolbarViewMode`、`libraryToolbarSelectionInfo` 等）；侧栏开关仍为 `mainSidebarToggleButton`；内嵌面板分别为 `libraryFilterInspector`、`batchPhotoInfoInspector`、`photoInfoInspector`；滑杆暴露为 `AXSlider`。

## 已知边界

- 工具栏合并后，每个集群是一个可自定义 item，用户不能单独拖动/隐藏集群内的某个按钮；这是换取紧凑宽度的代价。
- 文档反向转场使用网格缩略图作为飞行图，落位瞬间仍有极短的内容差异；0.10s 淡出用于压低重影。
- 真实库没有 docx 文件，Quick Look 通用文档转场未单独实测。
- 查看器缩放当前仍是上下限按钮 + 手势，没有新增滑轨；本轮“所有缩放控件”按“替换现有原生滑杆”理解，未改变查看器交互模型。
- `PhotoInfoInspectorPanelHost.swift` 已无调用点，可后续删除；`ViewerPresentationPolicy` / `LibraryInspectorPresentationPolicy` 中的浮动宽度常量可能需要清理。
- 内嵌面板依赖窗口宽度；极窄窗口下没有浮动 NSPanel 兜底，详情会直接占用画布宽度。
- 未提交：工作树仍有另一并发改造的 WIP，等整合后再提交。
