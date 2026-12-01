# 文档查看器 P1：PDF 原生查看（2026-12-01）

## 背景

P0 把文档查看器改成了"深色画布 + 纸面卡片"，但 PDF 仍由 Quick Look 渲染成一张单页卡片：内容区只有一页、翻页要依赖 QL 自带的底部横向滚动条，且页码浮层与查看器自身的素材计数职责重叠。用户要求把 PDF 改为应用内原生阅读：深色画布、连续滚动、页数可见（`m05659`）。

范围：仅 PDF。其他文档（Markdown/Word/Excel）继续 P0 的 Quick Look 纸面画布；图片继续 `ZoomablePhotoView`；视频/音频仍用默认应用外部打开，不做内嵌播放器。

## 交互设计

| 行为 | 结果 |
| --- | --- |
| 双击 PDF 缩略图 / 回车 | 进入现有沉浸查看器，内容区为 PDF 连续阅读列（`PDFView`，`.singlePageContinuous` + `.vertical`），左右为深色画布留白。 |
| 滚动 | 连续滚动整份 PDF；页与页之间保留页间隔与页面阴影，滚动条随阅读位置移动。 |
| 页码 | 查看器底部居中常驻胶囊"第 N 页 / 共 M 页"，随当前页更新，不依赖鼠标悬停或底部工具栏；与图片查看器底部计数（1 / 3）同一位置和同一视觉。 |
| 左右方向键 / 空格 | 仍是"上一张 / 下一张素材"（与图片查看器一致），不用于 PDF 翻页；PDF 翻页走滚动。 |
| 工具栏 | 与 P0 文档查看器一致：隐藏缩放、旋转、幻灯片等仅对图片有意义的控件，保留分享、信息、更多。 |
| 跨素材导航 | 从图片切到 PDF 时，PDF 从第 1 页开始并显示新文档页数；页码与素材计数（1/2 等）职责分离。 |

实现上没有使用系统 `QLPreviewPanel` 浮窗（会脱离查看器外壳），也没有把 PDF 拆成图片页，而是嵌入平台 `PDFView`，保留 PDF 的矢量渲染、文本选择与滚动体验。

## 实现

| 文件 | 说明 |
| --- | --- |
| `ImageGallery/Features/PhotoViewer/Views/Detail/PDFDocumentCanvas.swift`（新增） | `PDFDocumentCanvas` 只负责 PDF 视口与阅读位置上报：`PDFDocumentView`（`NSViewRepresentable`）配置 `PDFView`：`autoScales`、`.singlePageContinuous`、`.vertical`、页间隔、页面阴影、`underPageBackgroundColor`；监听 `.PDFViewPageChanged`，用 `onPositionChange`（`Task { @MainActor ... }`）把当前页回传给查看器；`PDFPagePosition` 值类型负责页码夹取与"未知页数"状态。页码本身不画在阅读画布上。 |
| `ImageGallery/Features/PhotoViewer/Views/PDFPageCounterView.swift`（新增） | `PDFPageCounterView` 渲染底部居中页码胶囊：`Typography.chromeIndex`、`viewerChromeCapsuleSurface()`、受 reduce-motion 控制的 `.numericText()` 过渡，带辅助功能标签，`allowsHitTesting(false)`。 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift` | 文档分支按扩展名分派：`.pdf` → `PDFDocumentCanvas`；其余文档 → P0 的 `DocumentCanvas`。`viewerCounter` 在 PDF 时显示 `PDFPageCounterView`，其他情况显示原有 `PhotoBottomCounterView` / 缩放手势反馈，二者共用底部居中槽位与 `PhotosChromeRhythm.viewerBottomInset`。 |
| `ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView.swift` | 持有 `pdfPagePosition` 与 `pdfPagePositionURL`；切换素材时先隐藏旧 PDF 的页码，等新文档上报后再显示，避免闪一帧旧值。 |
| `ImageGallery/UI/Copy/Copy+Detail.swift` | `viewerPDFPagePosition(current:total:)`：页码文案（三语）。 |
| `ImageGallery/UI/Copy/Copy+Accessibility.swift` | `a11yViewerPDFPagePosition(current:total:)`：页码辅助功能文案。 |
| `ImageGallery/Localizable.xcstrings` | 新增 `viewerPDFPagePosition` 与 `a11yViewerPDFPagePosition` 三语条目。 |
| `ImageGalleryTests/UI/PDFPagePositionTests.swift`（新增） | 4 个测试：页码夹取边界、空文档无已知页数、多页 PDF 的 `pageCount`、不可读 PDF 无页数。 |

设计约束：

- PDF 视口最大列宽复用 `DocumentPageMetrics.maximumPaperWidth`（840 pt），与纸面画布一致，超宽窗口下不会把 A4 页拉成巨幅。
- 页码只在 `PDFDocument` 成功打开后显示；空文档/损坏文件不显示"第 1 页 / 共 0 页"。
- 页变化回传使用 `Task { @MainActor in ... }`，避免在 SwiftUI 视图更新过程中同步改写 `@State`。
- 仍由查看器外壳负责键盘事件：方向键不会被 PDF 视口截走，混排素材可以逐项浏览。

## 验证

| 项目 | 结果 |
| --- | --- |
| 构建（build-for-testing） | **TEST BUILD SUCCEEDED**（`/tmp/ig-pdf2-dd`，含五个 target）。 |
| 单元测试 | 本功能定向测试 `ImageGalleryTests/UI/PDFPagePositionTests` **TEST EXECUTE SUCCEEDED**。构建时全量单测 1183 tests / 142 suites 有 2 个失败，均来自并行工作的另一 agent 在途缩略图尺寸改造（`ContentViewModelInitTests.swift:75` 期望 `thumbnailSize == 142`、`SettingsMigrationPolicyTests.swift:23` 期望 `normalizedThumbnailSize(200) == 207`），与本功能无关，未改其生产代码。 |
| 静态分析 | `scripts/run-static-analysis.py` PASS（localization-catalog 0 missing）。 |
| 发布门禁 | `scripts/release-gate.rb` 11/11 PASS。 |
| 契约测试 | `python3 -m unittest discover -s scripts/tests -p 'test_*.py'` 117 tests OK。 |
| 文档链接 | `scripts/check-docs-links.py --quiet` exit 0。 |

真机验证（隔离库，Debug 构建；样例为合成的 5 页 A4 PDF，无个人照片）：

- PDF 查看器为深色画布 + 连续白纸页，页码胶囊"第 1 页 / 共 5 页"位于查看器**底部居中**，不依赖悬停。
- 滚动到第 2 页后胶囊更新为"第 2 页 / 共 5 页"，水平位置不变。
- 截图测量（2800 px 宽窗口）：PDF 页码胶囊中心 x≈1622 px，图片查看器底部计数"1 / 3"白色文字中心 x≈1622 px，两者同轴；纵向基线一致，均位于底部 `viewerBottomInset` 上方。
- 图片查看器 1/3 → `→` → PDF 查看器 2/3：图片有缩放按钮、PDF 没有；PDF 页码从第 1 页开始，退出再进入会重置为第 1 页。
- 方向键在 PDF 画布聚焦时仍切换素材，不翻页。

## 截图

| 文件 | 内容 |
| --- | --- |
| `01-viewer-page1.jpg` | PDF 查看器第 1 页：深色画布、居中纸页、底部居中页码胶囊"第 1 页 / 共 5 页"、文档工具栏。 |
| `02-continuous-page1-to-page2.jpg` | 连续滚动：第 1 页页脚与第 2 页顶部同屏，页码仍为"第 1 页 / 共 5 页"。 |
| `03-viewer-page2-counter.jpg` | 滚到第 2 页后页码更新为"第 2 页 / 共 5 页"，胶囊水平居中不变。 |

## 已知限制与后续

- PDF 搜索、大纲/书签、页码跳转、双页/单页切换尚未提供；当前只保留连续滚动与页码。
- 不记住阅读位置：离开再进入同一 PDF 会从第 1 页开始；如需"上次读到哪页"要另做持久化。
- 超大 PDF 依赖 `PDFDocument` 的懒加载；页面滚动渲染成本未做压力测试，后续可加缩略图栏或页面缓存。
- 视频/音频仍是外部默认应用播放；若后续要做内嵌 `AVKit` 播放器，可与本查看器外壳复用。
- Quick Look 的 Word/Excel 页面仍带 QL 自带滚动条/页码浮层（P0 已知）；彻底统一需自建 OOXML 渲染，成本高于收益，暂不做。

## 复现（隔离库运行）

```bash
launchctl setenv IMAGEGALLERY_UI_TEST 1
open -n /tmp/ig-pdf2-dd/Build/Products/Debug/ImageGallery.app --args \
  -uitest-storage-root "$HOME/Library/Application Support/ImageGallery/UITestRuns/<UUID>" \
  -uitest-defaults-suite com.iridescent.ImageGallery.UITests.PDFManual
# 退出后务必：
launchctl unsetenv IMAGEGALLERY_UI_TEST
```

注意：storage root 最后一段必须是 UUID；不 unset 环境变量会让之后的单元测试宿主启动失败。导入面板中 `⌘⇧G` 前往路径后需要先点击路径文本框，再输入并回车。

## 变更范围

本功能只新增 PDF 查看器与页码文案/测试，不改文档模型、数据库 schema、导入管线与其他素材类型的打开方式。提交时与 P0 纸面画布、文档缩略图规范化分开或合并由收口批次决定；当前工作树同时存在其他 agent 的未提交 UI 迁移改动，本功能不包含它们。

## 修订：页码移到与图片查看器一致的底部居中（2026-12-01）

P1 首版把页码画在阅读画布右下角。用户要求与图片查看器保持一致（`m05816`），因此改为：

- 页码状态从 `PDFDocumentCanvas` 上提到 `PhotoDetailView`，由 `PhotoDetailView+Canvas.viewerCounter` 与图片计数共用底部居中槽位；
- 新增 `PDFPageCounterView` 渲染胶囊，`PDFDocumentCanvas` 只上报阅读位置；
- 用 `pdfPagePositionURL` 门控，切换素材时不会短暂显示上一份 PDF 的页码；
- 截图与本证据文档已按新位置重拍/更新。
