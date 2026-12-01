# 文档缩略图网格排列修复（2026-12-01）

## 用户反馈

"文档的缩略图排列的不够规整。不像图片缩略图排列一样。"——同一行文档卡片宽度忽宽忽窄，同类 Markdown 也各是不同形状。

## 根因

1. **Quick Look 返回的渲染比例因格式而异，Markdown 固定是正方形。** 用与 App 相同的请求（256pt @2x，共 512px）逐一实测：

   | 文件 | Quick Look 输出（px） | 宽高比 |
   | --- | --- | --- |
   | 素材库导入说明.md | 512 × 512 | 1.000（正方形） |
   | 素材库说明.docx | 396 × 512 | 0.773 |
   | 素材清单.xlsx | 504 × 380 | 1.326 |
   | PDF预览样例.pdf | 396 × 512 | 0.773 |

   把请求改成 181 × 256pt 的竖版，Markdown 仍然返回 512 × 512：Quick Look 对 Markdown 固定生成正方形页面，忽略请求长宽比。

2. **网格直接用 Quick Look 输出的固有比例摆图。** 每个网格 cell 的缩略图画布是正方形（`ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:139-146`，`heightAnchor == widthAnchor`），`layoutPhotoContent()`（`NativePhotoCollectionItem+Layout.swift:56-116`）再把图片按自身比例 aspect-fit 进这个正方形。于是 Markdown 卡片填满整个 cell 宽度，PDF/Word 卡片窄一截，同一行宽度参差；横向页面（表格）在正方形里垂直居中，顶边也和相邻卡片不齐。

3. **网格与查看器各用各的纸张比例。** 查看器 P0 已经按格式规范纸张（`DocumentPageMetrics`：文档竖版 A4、表格横向、幻灯片 16:9），缩略图却仍用 Quick Look 的原始比例——同一个 Markdown 在网格里是正方形、在查看器里是 A4，单一来源缺失。

实测修复前（真实库 4 个文档，2x 像素，高均为 550）：卡片宽度 **550 / 548 / 390 / 548**；连列表行里的缩略图也随格式变形。

## 修复

| 文件 | 说明 |
| --- | --- |
| `ImageGallery/Core/Document/DocumentPageThumbnailComposer.swift`（新增） | 把 Quick Look 渲染图重绘成规范纸张比例：白底、顶部对齐、最长边等于该缩略图尺寸档；比例差 ≤3% 时原样返回（PDF 已按 mediaBox 测量，避免无谓重绘）。 |
| `ImageGallery/Core/Cache/DocumentThumbnailGenerator.swift` | 拿到 Quick Look 的 CGImage 后先 `DocumentPageThumbnailComposer.compose(...)`，再写内存/磁盘缓存。 |
| `ImageGallery/Core/Document/DocumentPageMetrics.swift`、`DocumentPaperAspect.swift`（从 `Features/PhotoViewer/Views/Detail/` 移入） | 纸张几何与 PDF 页面测量成为网格缩略图与查看器共用的单一来源。 |
| `ImageGallery/Core/Cache/DiskThumbnailCache.swift` | 磁盘缓存目录 `Caches/Thumbnails/v1` → `v2`：缓存键没有内容版本位，旧的正方形文档缩略图会继续命中并掩盖修复。 |

验收标准：网格/列表/胶片带/相册封面拿到的文档缩略图都已是规范纸张形状，且与查看器的纸张一致。

## 验证

- 真实库（42 图片 + 4 文档：3 个 Markdown + 1 个 PDF）修复后：4 个文档卡片宽度 **386 / 388 / 390 / 388**（高 550），全部 A4 竖版、顶部对齐，行内等宽；图片行行为不变。
- 列表视图行内缩略图正常（纸张缩略图居中裁切，无变形）。
- 单元测试：**1173 tests / 141 suites passed**（新增 `ImageGalleryTests/Cache/DocumentPageThumbnailComposerTests.swift` 5 个测试：方形→竖版、竖版保持、横版→横向、尺寸档缩放、异常比例兜底）。
- 门禁：`run-static-analysis.py` PASS；`release-gate.rb` 11/11 PASS；`unittest discover scripts/tests` 117 tests OK；`check-docs-links.py` 通过；`git diff --check` clean。
- 集成：`build-for-testing` **TEST BUILD SUCCEEDED**。

## 截图

| 文件 | 内容 |
| --- | --- |
| `00-before.jpg` | 修复前：3 个 Markdown 是正方形宽卡片，PDF 是竖版窄卡片，行内宽度参差。 |
| `01-after.jpg` | 修复后：4 个文档统一 A4 竖版纸面，等宽、顶部对齐。 |

截图只截取文档行，不含用户照片。

## 已知限制

- 本轮只统一"页面形状"，不改变渲染引擎：Word/Excel/PDF 仍由 Quick Look 画页，Markdown 仍由 Quick Look 的 Markdown 渲染器绘制（P1 自建排版仍未开始）。
- 纸张形状按格式区分（文档竖版、表格横向、幻灯片 16:9），与查看器一致；如果希望所有文档强制单一比例（全部 A4），需要再改 `DocumentPageMetrics` 的映射。
- 磁盘缓存版本升级是一次性的：v2 首次打开会重新生成缩略图（照片缩略图同样走 v2，懒加载重建）。
