# Toolbar 架构：从 NSToolbar 到 SwiftUI ToolbarContent

> 历史说明：本文在 V4.9.6 记录过 AppKit `NSToolbar` 自定义方案（含
> `allowsUserCustomization = true`、`ToolbarController`、`Identifier` enum、
> "Customize Toolbar…" 菜单）。该路线**已被移除**。本文已重写以反映当前
> 实现；下方引用旧 API 的段落仅作版本演进记录，不代表当前代码。

## 当前实现（现行）

主窗口工具栏使用 SwiftUI 原生声明式 API：

- `NativePhotosToolbar: ToolbarContent`（`Scenes/MainWindow/PhotosStyle/Toolbar/NativePhotosToolbar.swift`）
  定义所有 toolbar item，带稳定 `ToolbarItem(id:)`。
- 挂载点：`PhotosMainWindowView.toolbarRoutedContent` 的 `.toolbar { routedToolbar }`
  （`Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift:122`），
  并按 `mode.toolbarMode` 在 library / context 两套工具栏间切换（:187）。
- 外观由系统接管：搜索用原生 `NSSearchField`（`ToolbarSearchField`），
  图标分组用 `ControlGroup`（`UI/Components/ToolbarIconStyle.swift:43`），
  让当前 macOS appearance（含 Liquid Glass）决定材质与光学尺寸。
- 空间不足时由 SwiftUI/AppKit 自动溢出为系统标准溢出菜单，不自绘。

### 交互含义

- 搜索项置于 `.primaryAction`，但在窄窗口下会先于导航项让出宽度，
  避免搜索框独占工具栏、把浏览控制全部挤进溢出菜单。
- 视图切换 / 筛选 / 排序 / 密度按「对当前集合的影响程度」排序，
  密度只作用于网格，因此在紧凑布局中优先级最低。

## 已移除的旧方案（历史记录）

以下 V4.8.x–V4.9.6 时期的配置**当前源码中均不存在**，不要按此维护：

- `ContentView.configureNSToolbar` / `allowsUserCustomization` /
  `autosavesConfiguration` / `displayMode = .iconOnly` /
  `centeredItemIdentifiers = [.search]`
- `ToolbarController.swift` 与 `Identifier` enum、
  `toolbarDefaultItemIdentifiers`、`paletteLabel`
- View 菜单的 "Customize Toolbar…" 项

因此用户当前**不能**重排 / 自定义主窗口工具栏；如需恢复该能力，
必须回到 `NSWindowController` + `NSToolbar` 路线并重新实现，
而不是修改上列已不存在的符号。

唯一保留的 `NSToolbar` 位于照片信息检查器面板
（`Features/PhotoViewer/Views/PhotoInfoInspectorPanelHost.swift`），
且显式关闭自定义（`allowsUserCustomization = false`），属标准面板行为。
