# 文档类素材缩略图与内嵌查看器验证（2026-12-01）

## 背景

导入 Markdown、PDF、Excel（xlsx）、Word（docx）后，网格只显示通用文档符号，
沉浸查看器也不接收文档（双击走系统 Quick Look 浮窗或默认应用）。本轮补上：

1. 网格、列表、相册封面、胶片带、导入预热统一使用 Quick Look 缩略图；
2. 文档双击进入现有沉浸查看器，中区嵌 `QLPreviewView`，图片仍用 `ZoomablePhotoView`；
3. 文档在查看器内隐藏缩放/旋转/幻灯片，方向键始终切换素材，上下文菜单提供
   「在默认应用中打开」。

本轮范围仅文档。视频、音频保持原有的默认应用打开行为。

## 实现位置

- 缩略图：`ImageGallery/Core/Cache/DocumentThumbnailGenerator.swift`（Quick Look
  `QLThumbnailGenerator`，复用内存/磁盘缩略图缓存与 600s 失败负缓存，并发上限 2）。
- 接入点：`NativePhotoCollectionItem+Thumbnail.swift`、`PhotoListView.swift`、
  `AlbumCoverImage.swift`、`PhotoViewerFilmstripView.swift`、`ImageImporter+Import.swift`。
- 角标与辅助功能：`NativePhotoCollectionItem+Metadata.swift`（文档角标）、
  `NativePhotoCollectionItemSupport.swift`（「按下打开预览」）。
- 查看器：`DocumentPreviewView.swift`、`PhotoDetailView+Canvas.swift`（按类型分派画布）、
  `PhotoDetailView+Actions.swift`（文档禁用缩放/幻灯片）。
- 入口：`LibraryMediaKind.isRenderableInViewer` 纳入文档；`GridViewModel+Operations`
  仍把视频/音频交给默认应用；`PhotosMainContentView+SharedTransition.swift` 跳过文档转场。
- 工具栏与文案：`ViewerToolbar.swift`（文档隐藏缩放与旋转/幻灯片）、
  `Localizable.xcstrings`（openInDefaultApp / mediaOpenPreviewHint 三语）。

## 验证（2026-12-01，macOS 27.2.1、Xcode 27.2，Debug 隔离图库）

手动端到端：以 `-isolated-review -uitest-storage-root <UUID>` 启动独立图库，导入
md / docx / xlsx / pdf 各一份，并另导入两张 JPEG 做图片回归。

| 验证项 | 结果 |
| --- | --- |
| 网格中文档显示真实缩略图 + 「文档」角标 | 通过（图 01） |
| 双击/回车进入查看器，md 可读 | 通过（图 02） |
| docx 页面预览 | 通过（图 03） |
| xlsx 表格预览 | 通过（图 04） |
| pdf 页面预览 | 通过（图 05） |
| 查看器内 ←/→ 在 md/docx/xlsx/pdf 间切换 | 通过（1/4 → 4/4） |
| 文档查看器隐藏缩放/旋转/幻灯片工具项 | 通过（截图无缩放按钮） |
| 上下文菜单「在默认应用中打开 / 显示信息 / 在 Finder 中显示 / 删除」 | 通过（图 06） |
| 检查器对文档显示尺寸、比例为「—」并列出文件大小 | 通过 |
| 图片查看器回归（缩放按钮、画布、1/6 → 2/6 混排切换） | 通过 |
| 点击 QL 画布后方向键仍切换素材 | 通过 |

自动门禁（同一工作树）：

- `xcodebuild build-for-testing`：** TEST BUILD SUCCEEDED **
- 单元测试：`Test run with 1160 tests in 138 suites passed`
- `python3 scripts/run-static-analysis.py`：PASS（localization 0 missing）
- `ruby scripts/release-gate.rb`：All 11 release gates PASS
- `python3 -m unittest discover -s scripts/tests -p 'test_*.py'`：117 tests OK
- `python3 scripts/check-docs-links.py --quiet`、`git diff --check`：通过

## 截图

- 01-document-grid：四份文档的网格缩略图与角标
- 02-viewer-markdown：md 查看器
- 03-viewer-word：docx 查看器
- 04-viewer-spreadsheet：xlsx 查看器
- 05-viewer-pdf：pdf 查看器
- 06-document-context-menu：文档上下文菜单

截图来自隔离测试图库，仅含本轮生成的合成样例文档；未包含任何用户照片。

## 已知限制

- Markdown 由系统 Quick Look 按纯文本呈现，不做 Markdown 排版渲染；如需排版预览，
  需要自建 Markdown 渲染器，属独立议题。
- 内嵌预览的缩放/翻页由 Quick Look 自己处理，应用工具栏不提供缩放；方向键仍切换素材。
- `QLPreviewView` 尚未在 App Sandbox 的 Release 构建与深色外观下单独验收。
- 视频、音频维持默认应用打开；如后续要统一，可复用本画布分派接入 AVKit。
- 本批改动与另一条在途 UI 迁移工作共享
  `PhotosMainWindowView+Toolbar.swift` 的一行调用点；提交时只合入该行
  （以 HEAD 版本 + 该行为准），工作树中对方未提交的改动保持不动。
