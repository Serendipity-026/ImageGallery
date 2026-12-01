# 文档查看器 P0：纸面画布（2026-12-01）

## 背景

文档（Markdown/Word/Excel/PDF 等）双击进入查看器后，Quick Look 内容区铺满整个画布，深色界面里变成一整块白屏；用户反馈"不喜欢主内容区满屏都是文件"。P0 的目标是先把呈现方式改成"深色画布 + 纸面卡片"，不改渲染引擎、不改图片查看器；PDF 原生查看（P1）与 Markdown 自建排版（P1）等用户看过 P0 截图后再决定。

范围：仅文档。图片仍用 ZoomablePhotoView 全幅显示；视频/音频保持外部默认应用打开。

## 实现

| 文件 | 说明 |
| --- | --- |
| `ImageGallery/Core/Document/DocumentPageMetrics.swift`（新增） | 纸张几何单一来源：竖版 1/1.414、横向 1.414、宽屏 16/9、最大宽 840；表格→横向、幻灯片→宽屏、其余→竖版；`fittedPaperSize` 在画布内等比缩放并兜底异常尺寸。查看器与缩略图共用。 |
| `ImageGallery/Core/Document/DocumentPaperAspect.swift`（新增） | 读取 PDF 首页 mediaBox 得到真实页面比例；非 PDF 回退到模板比例。 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/DocumentCanvas.swift`（新增） | 深色画布里的纸面卡片：上下左右留白、圆角 `Radius.xs`、`Elevation.elevated` 阴影、最大宽度 840。 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift` | 文档分支由满屏 `DocumentPreviewView` 改为 `DocumentCanvas`。 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/DocumentPreviewView.swift` | 纸面固定浅色外观（`NSAppearance(named: .aqua)`），避免 Quick Look 跟随深色主题把纸涂黑。 |
| `ImageGalleryTests/UI/DocumentPageMetricsTests.swift`（新增） | 5 个测试：格式→比例、等比适配、最大宽度、异常几何。 |
| `ImageGalleryTests/UI/DocumentPaperAspectTests.swift`（新增） | 3 个测试：PDF mediaBox（300×500 → 0.6）、表格/幻灯片模板比例、不可读 PDF 回退竖版。 |

## 验证

- 构建：`xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-p0-dd OTHER_SWIFT_FLAGS='-disable-sandbox' build-for-testing` → **TEST BUILD SUCCEEDED**。
- 单元测试：1168 tests / 140 suites passed（`test-without-building -only-testing:ImageGalleryTests`，伪终端方式运行）。
- 门禁：`run-static-analysis.py` PASS；`release-gate.rb` 11/11 PASS；`unittest discover scripts/tests` 117 tests OK；`check-docs-links.py` 通过。
- 真机（隔离库，Debug 构建）：Markdown/Word 竖版纸面、Excel 横向纸面、图片仍全幅。截图见本目录。
- 后续修复：网格里的文档缩略图此前仍按 Quick Look 原始比例绘制（Markdown 是正方形），与查看器的纸面比例不一致；已在 `docs/evidence/document-thumbnail-grid-fix-2026-12-01.md` 修复为同一纸张形状。
- 后续 P1：PDF 已从 Quick Look 纸面卡片换成 PDFKit 连续阅读列（深色画布、连续滚动、常驻页码），见 `docs/evidence/pdf-native-viewer-2026-12-01.md`；其他文档仍使用本页的纸面画布。

## 截图

| 文件 | 内容 |
| --- | --- |
| `01-viewer-markdown.jpg` | Markdown 查看器：深色画布 + 竖版白纸，黑字白底。 |
| `02-viewer-word.jpg` | Word 查看器：竖版纸面；Quick Look 自带底部横向滚动条与页码浮层（P0 已知）。 |
| `03-viewer-spreadsheet.jpg` | Excel 查看器：横向纸面；表格停在页面左上角（P0 已知，P1 改善版面）。 |
| `04-document-grid.jpg` | 侧栏"文档"筛选：11 个文档缩略图与类型角标。 |

对照：改造前满屏白页见 `docs/evidence/document-preview-2026-12-01/02-viewer-markdown.jpg`、`03-viewer-word.jpg`、`04-viewer-spreadsheet.jpg`。

## 已知限制（P0 接受）

- Word/Excel 仍由系统 Quick Look 渲染，因此会带出 QL 自身的滚动条/页码浮层；要彻底消除需 P1 换 PDFKit 或自建渲染。
- Excel 页面内容占左上角，大片空白；P1 可改页面适配或表格视图。
- 本轮未取得 PDF 真机截图（样例导入受打开面板脚本限制），PDF 比例由单元测试覆盖（mediaBox 300×500 → 0.6）。

## 复现（隔离库运行）

```bash
launchctl setenv IMAGEGALLERY_UI_TEST 1
open -n /tmp/ig-p0-dd/Build/Products/Debug/ImageGallery.app --args \
  -uitest-storage-root "$HOME/Library/Application Support/ImageGallery/UITestRuns/<UUID>" \
  -uitest-defaults-suite com.iridescent.ImageGallery.UITests.PaperCanvas
# 退出后务必：
launchctl unsetenv IMAGEGALLERY_UI_TEST
```

注意：storage root 最后一段必须是 UUID；不 unset 环境变量会让之后的单元测试宿主启动失败。
