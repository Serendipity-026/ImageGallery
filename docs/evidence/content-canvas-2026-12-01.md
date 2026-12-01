# 内容画布与工具栏分层（2026-12-01）

## 目标

Main 窗口的顶部工具栏与内容画布必须始终有明显层次：工具栏保持窗口表面色，所有内容区（空状态、网格、列表、图片/PDF/文档查看器）统一使用更深（深色外观）或更浅灰（浅色外观）的内容画布。

用户报告（m06046 / m06401）：查看看大图时工具栏与内容区有区分，但查看文档、以及部分图库界面时两者看起来相同；要求任何情况下都保持层次。

## 根因（两项叠加）

### A. macOS 27 上系统语义色坍缩

旧实现用 `NSColor.underPageBackgroundColor` 作为查看器画布，用 `NSColor.windowBackgroundColor` 作为工具栏。实测（`/tmp/colors`，`NSColor` 解析值）：

| 颜色 | 深色 | 浅色 |
| --- | --- | --- |
| windowBackgroundColor（工具栏） | 0.118 | 1.000 |
| underPageBackgroundColor（旧画布） | 0.157 | 0.965 |

浅色下仅差 0.035（246 vs 255），深色下画布反而比工具栏更亮（层级反转）。文档/图片查看器的深色画布因此与工具栏几乎同色；图库、空状态、概览直接使用 `windowBackgroundColor`，与工具栏完全同色。

### B. AppKit 网格视图自带不透明填充

即使页面背景已换成内容画布 token，网格仍显示 `controlBackgroundColor`（深色 #202020，≈工具栏色）。运行时用 lldb 检查视图层级确认：`NativePhotoGridScrollView` 的 `drawsBackground` 被 AppKit 重新置为 `true`，`NSCollectionView` 也以不透明 control 背景填充，把 SwiftUI 页面画布完全盖住。

## 修复

| 文件 | 改动 |
| --- | --- |
| `ImageGallery/UI/DesignTokens/ContentCanvasPalette.swift` | 新增内容画布调色板：深色 0.05（高对比 0.0）、浅色 0.90（高对比 0.82），NSColor 动态色跟随外观与「增强对比度」；解析工具 `color(for:increaseContrast:)`、`currentGray(for:)` |
| `ImageGallery/UI/DesignTokens/Base+Surface.swift` | `Surface.canvas` 仅保留给窗口 chrome（工具栏、侧栏底色）；新增 `Surface.contentCanvas` / `Surface.contentCanvasNSColor`；移除 `viewerCanvas` |
| `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView.swift` | 页面背景始终使用 `Surface.contentCanvas`（不再只在查看器时生效）；查看器覆盖层与 immersive stack 同 token |
| `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView+EmptyState.swift` | 空状态背景改为内容画布 |
| `ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift` | Table 使用 `.scrollContentBackground(.hidden)` + 内容画布背景 |
| `ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotosCollectionGrid.swift` | `documentView` 安装后设置 `collectionView.backgroundColors = [NSColor.clear]`、`scrollView.drawsBackground = false`，让页面画布透出 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift`、`PDFDocumentCanvas.swift`、`ZoomablePhotoView.swift`、`ImmersivePhotoStackWrapper.swift` | 画布背景改用 `Surface.contentCanvas` / `contentCanvasNSColor` |
| `ImageGalleryTests/UI/ContentCanvasPaletteTests.swift` | 6 个单测：深/浅色与工具栏分离阈值、增强对比度更远、外观解析、动态色深浅关系 |

## 验证（窗口 1400×860，截图 2×）

| 场景 | 工具栏 | 侧栏 | 内容画布 |
| --- | --- | --- | --- |
| 深色：修复前网格 | 30 | 39 | 32（≈工具栏） |
| 深色：修复前空状态（仅 token 已改） | 30 | 39 | 13 |
| 深色：修复后 网格 / 列表 / 查看器 | 30 | 39 | 13（列表行 24） |
| 浅色：修复前空状态 | 255 | 245 | 255（同工具栏） |
| 浅色：修复后 空状态 / 网格 / 列表 / 查看器 | 255 | 245 | 229 |

查看器覆盖图片、PDF、Markdown、Word 四种素材，内容画布取值一致；PDF/Word 页纸仍为纯白，与画布对比明确。

## 截图

- `01-before-dark-grid.jpg`：修复前深色网格，内容 32 与工具栏 30 几乎同色。
- `02-before-light-empty.jpg`：修复前浅色空状态，内容与工具栏同为 255。
- `03-after-dark-grid.jpg`：修复后深色网格，画布 13 与工具栏 30 分层。
- `04-after-dark-list.jpg`：修复后深色列表。
- `05-after-dark-viewer-pdf.jpg`：修复后深色 PDF 查看器。
- `06-after-light-empty.jpg`：修复后浅色空状态。
- `07-after-light-grid.jpg`：修复后浅色网格。
- `08-after-light-list.jpg`：修复后浅色列表。
- `09-after-light-viewer-pdf.jpg`：修复后浅色 PDF 查看器。

## 同类排查

- 图库网格、列表、空状态、相簿概览、重复项审查都位于主内容区，共用同一页面画布，因此一并获得分层。
- 侧栏保持「窗口表面 + 4.5% 前景叠加」，与内容画布原本就有层次，不改。
- 查看器内的胶片带、检查器、计数胶囊属于 chrome 材质，随画布形成层级。
- 设置窗口没有 window toolbar，不涉及此问题。
- 应用内只有 `NativePhotosCollectionGrid` 一处 AppKit 滚动视图，其他内容均为 SwiftUI 视图，无第二个需要透明化的 AppKit 表面。

## 限制

- 「增强对比度」取值由单测覆盖，真机截图只验证默认对比度。
- 画布颜色为应用自绘（非系统材质），浅色下为中性浅灰；如未来希望更接近系统「纸张」观感，可再调 `ContentCanvasPalette` 灰度。
