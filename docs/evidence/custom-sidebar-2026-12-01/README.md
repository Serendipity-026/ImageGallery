# 自绘侧栏、主题与字体证据（2026-12-01–02）

## 范围

主窗口与设置窗口共用一套设计令牌和自绘控件。本轮在侧栏改造基础上完成工具栏/侧栏/画布配色、文字与图标 ink、面板分割线、设置窗口无标题栏以及自绘缩放滑轨。

- `ImageGallery/UI/DesignTokens/ChromePalette.swift`：工具栏/侧栏底色，深色 RGB(0.182,0.182,0.178)、浅色 RGB(0.984,0.984,0.981)，Increase Contrast 时分别加深/提亮。
- `ImageGallery/UI/DesignTokens/ContentCanvasPalette.swift`：内容画布，深色 RGB(0.141,0.141,0.136)、浅色 RGB(0.959,0.959,0.954)，Increase Contrast 同步调整。
- `ImageGallery/UI/DesignTokens/InkPalette.swift`：正文/图标 ink，深色主色 RGB(0.940,0.940,0.932)、次要 RGB(0.698,0.695,0.683)；浅色主色 RGB(0.146,0.146,0.141)、次要 RGB(0.483,0.479,0.469)。Increase Contrast 时主色推向纯白/纯黑，次要色同步增强。`Surface.textPrimary`、`Surface.textSecondary`、`Surface.textTertiary` 已全部映射到该令牌。
- 语义色清理：生产视图中 29 个文件的原生 `.primary`/`.secondary` 前景色改为 `Surface.textPrimary`/`Surface.textSecondary`，避免系统语义色覆盖产品 ink。可用 `rg 'Surface\\.text(Secondary|Primary)' ImageGallery` 复查全部调用点。
- `ImageGallery/UI/DesignTokens/SidebarStyle.swift`：侧栏选中色，深色 RGB(0.784,0.532,0.394)、浅色 RGB(0.717,0.453,0.320)。选中文字/图标为近黑 ink；失焦时填充降为 62% 不透明度，标题/计数保持可读。
- `ImageGallery/UI/DesignTokens/Typography.swift`：系统字体，语义字号整体加粗一档（body/callout/caption medium，title2 semibold，sidebar section header semibold，settings row title medium）。
- `ImageGallery/UI/Components/Sidebar/SidebarStyle.swift`、`SidebarRow.swift`、`SidebarKeyboardNavigation.swift`：自绘侧栏选中/悬停/按压/失焦样式、行级按钮语义、↑/↓/Home/End 导航。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Sidebar/PhotosSidebar.swift` 等：主侧栏由 `List(selection:)` 改为 `ScrollView + VStack`，删除 `SidebarSelectionHighlight` 的私有 NSOutlineView 抑制逻辑。
- `ImageGallery/Scenes/Settings/Views/SettingsSidebar.swift`：设置侧栏复用同一行组件与键盘导航。
- 面板分隔：主窗口在工具栏/侧栏与内容画布交界处使用 1pt `Surface.separator`，设置窗口在左右两栏之间使用 1pt 竖线；设置窗口顶部不再有标题栏分隔线。
- `ImageGallery/App/MainWindowReopenBridge.swift`：设置窗口保留原生 traffic lights，但 `WindowIdentityNSView.applyIdentifier()` 在识别到 `ImageGallery.SettingsWindow` 后设置 `titleVisibility = .hidden`、`titlebarAppearsTransparent = true`、`titlebarSeparatorStyle = .none`。macOS 27 的 Settings scene 会忽略 `.windowStyle(.hiddenTitleBar)`，因此这里是 AppKit 兜底。
- `ImageGallery/UI/Components/ChromeSlider.swift`：3pt 滑轨 + 12pt 圆形滑块；已划过的轨道与滑块使用 `InkPalette.primary`，未划过的轨道使用 `InkPalette.secondary.opacity(0.42)`，不再使用系统蓝色。保留 `AXSlider` 语义、键盘、焦点环和禁用态。
- `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/NativePhotosToolbar.swift`：工具栏 `library.thumbnailZoom` 使用 `ChromeSlider`，identifier 仍为 `libraryThumbnailZoomSlider`。
- `ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift`：设置页缩略图间距/圆角两处滑杆已替换为 `ChromeSlider`，identifier 仍为 `settingsThumbnailSpacingSlider` / `settingsThumbnailCornerRadiusSlider`。
- `ImageGallery/UI/Components/WindowToolbarSidebarToggleStyler.swift`：保留 `NavigationSplitView` 自动注入的原生侧栏开关的 leading 槽位、action、AX 与 `⌃⌘S`，把 `item.view` 换成 `SidebarToolbarToggleButton`，并移出 `NSToolbarPlatterView` 内的 `NSGlassEffectView` 内容、隐藏玻璃胶囊。内容持有视图移出后必须切回 autoresizing 并恢复 36×52 frame，否则 Auto Layout 会把它重置为 0，platter 会吞掉鼠标点击。
- `ImageGallery/UI/Components/SidebarToolbarToggleButton.swift`：自绘开关按钮，32×32 hover 形状与工具栏按钮一致，identifier 为 `mainSidebarToggleButton`。

主工具栏 identifier 当时为 `imageGallery.mainToolbar.v4`。此前试验曾移除系统侧栏项，NSToolbar 会把移除结果写进旧版本标识符的 customization；新 identifier 让默认项列表重新从系统 toggle 开始，避免旧配置回放空槽。后续合并工具栏项时已升至 `imageGallery.mainToolbar.v5`，并改为紧凑集群布局，详见 [工具栏、设置、内嵌面板与文档转场证据](../chrome-toolbar-panels-2026-12-02/README.md)。

## 截图

主窗口截图使用 3 张合成渐变图 fixture，不含个人照片；设置截图沿用同一构建的界面状态，均来自 1400×860 pt、@2x 的窗口（主窗口 2800×1720 px，设置窗口 1640×1200 px）。

| 主窗口（深色） | 设置（深色） |
| --- | --- |
| ![主窗口深色](main-dark.png) | ![设置深色](settings-dark.png) |

| 主窗口（浅色） | 设置（浅色） |
| --- | --- |
| ![主窗口浅色](main-light.png) | ![设置浅色](settings-light.png) |

| 主窗口（浅色·窗口失焦） |
| --- |
| ![主窗口浅色失焦](main-light-inactive.png) |

| 工具栏缩放滑轨（深色） | 工具栏缩放滑轨（浅色） |
| --- | --- |
| ![缩放滑轨深色](zoom-slider-dark.png) | ![缩放滑轨浅色](zoom-slider-light.png) |

侧栏选中填充使用动态强调色：深色 RGB(0.784,0.532,0.394)、浅色 RGB(0.717,0.453,0.320)。窗口聚焦时标题/图标为近黑 ink；失焦时填充降为 62% 不透明度，标题/图标/计数仍使用近黑 ink，因此两种外观下正文对比度均 ≥ 4.5:1。Increase Contrast 时叠加细描边。

## 验证

- 构建：`xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-theme-dd OTHER_SWIFT_FLAGS='-disable-sandbox' build-for-testing`，`TEST BUILD SUCCEEDED`。
- 单测：全量 `1217 tests / 146 suites` 中 1215 通过；仅 2 个失败来自另一并发改造的 `ThumbnailSizingPolicy`（`ContentViewModelInitTests.swift:75` 期望 thumbnailSize == 142、`SettingsMigrationPolicyTests.swift:23` 期望 normalizedThumbnailSize(200) == 207 的旧断言），与本轮侧栏/主题无关。新增 `InkPaletteTests` 6 项全部通过。
- UI 测试：以下 6 项全部通过（`SettingsWindowIsolationTest` 先因测试仍使用旧菜单标题“导入图片…”失败，产品实际为“导入媒体…”，修正断言后通过）：
  - `SidebarGridResizeTest/test_thumbnailZoomButtonsMoveBetweenPresets`（同时验证自绘滑轨仍暴露 `AXSlider` 且 +/- 按钮有效）
  - `SidebarGridResizeTest/test_sidebarToolbarButtonTogglesSidebar`
  - `ImmersiveViewTest/test_sidebarToggleWorksInViewer`
  - `ImmersiveViewTest/test_viewerInheritsHiddenLibrarySidebar`
  - `NativeCommandMenuTest/test_standardSidebarShortcutTogglesSidebar`
  - `SettingsWindowIsolationTest/test_settingsRemainsIsolatedWhenMainWindowClosesAndReopens`
- 门禁：`run-static-analysis.py` PASS、`release-gate.rb` 11 gates PASS、`scripts/tests` 119 tests OK（1 advisory killed）、`check-docs-links.py --quiet` exit 0、`git diff --check` 无错误。
- 像素核对：深色主窗口侧栏/工具栏 (46,46,45)、画布 (36,36,35)，分隔线 (62,62,61)；浅色侧栏/工具栏 (251,251,250)、画布 (245,245,243)。设置窗口深色左栏 46/右栏 36，浅色 251/245。
- 视觉手动验证：深/浅色侧栏开关均无玻璃胶囊，位置在原 leading 槽；鼠标悬停只出现 32×32 圆角 hover 形状；设置窗口无标题文字、无顶部横线，红黄绿灯保留；浅色失焦时 pastel 选中 pill 上近黑标题/计数仍清晰；缩放滑轨深色为近白、浅色为近黑，未划过轨道为中性灰，无蓝色。
- 交互手动验证：点击开关可隐藏/显示 library 侧栏；viewer 模式点击可切换 viewer 侧栏；library↔viewer 多次切换后 platter 未回归；`⌃⌘S` 与“显示/隐藏边栏”菜单命令仍有效。
- AX：系统侧栏项仍是 toolbar 的 leading 槽 `AXGroup`（desc 为“隐藏边栏/显示边栏”），内部为 `AXButton`（desc “切换侧边栏”，identifier `mainSidebarToggleButton`）；侧栏行为 `AXButton`（label/desc 为行名，value 为计数）；可折叠分区标题为 `AXButton`，value 为“已展开/已折叠”；缩放控件对辅助功能暴露为 `AXSlider`。

## 已知边界

- 相册/项目树的子层级仍由 `DisclosureGroup` 管理展开与缩进，以保留现有拖放和递归语义；行本身已使用共享 `SidebarSelectableRow`。
- `WindowToolbarSidebarToggleStyler` 依赖 macOS 当前内部类 `NSToolbarPlatterView`、`NSGlassEffectView` 和标识符 `com.apple.SwiftUI.navigationSplitView.toggleSidebar`。若系统升级改变这些内部结构，玻璃胶囊可能回归；当前 macOS 27 没有公开 API 可定制该 injected item 的外观。它不应被当作长期稳定的 AppKit 契约。
- 移出内容持有视图后需要显式恢复 autoresizing；若后续系统改变内容持有视图的布局方式，需重新检查点击命中。
- 设置窗口标题隐藏依赖 AppKit 兜底；若未来 macOS Settings scene 正确响应 SwiftUI 的 `.windowStyle(.hiddenTitleBar)`，可移除该兜底。
- 若用户通过工具栏自定义移除侧栏项，系统按原生行为不再自动恢复；这不是本改造新增的逻辑。
- 本轮未提交：工作树还有另一并发改造的 WIP，且共享文件中的侧栏/网页媒体行依赖其 `LibraryMediaKind.webLink` / `stats.webLinkCount`，需与对方 WIP 一并整合或单独剔除后再提交。
