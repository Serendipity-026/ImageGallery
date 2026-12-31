# 01｜文档渲染与阅读质感

2026-12-28 · macOS 27.3.1 · Debug · 1470 × 923 pt · 独立测试图库 · [验证摘录](checks.txt)

## 实窗对照

每次从图库双击打开，记录默认画面，按一次 ⌘+，再在阅读区向下滚动相同距离。图中滚动位置用于观察重排，不要求修复前后显示同一段文字。

| 文件 | 默认 | 放大 | 滚动 |
|---|---|---|---|
| 中文功能说明，原版 | [首屏](before-md-default.png) | [表格](before-md-zoom.png) | [正文](before-md-scroll.png) |
| 中文功能说明，修订版 | [首屏](after-md-default.png) | [表格](after-md-zoom.png) | [正文](after-md-scroll.png) |
| ENERGY STAR，原版 | [首页](before-pdf-default.png) | [水平滚动条](before-pdf-zoom.png) | [下半页](before-pdf-scroll.png) |
| ENERGY STAR，修订版 | [首页](after-pdf-default.png) | [水平滚动条](after-pdf-zoom.png) | [下半页](after-pdf-scroll.png) |

Markdown 的“图库”表格原先需要横向滚动，第三列多行文字与下一行重叠。修订后，短列按内容收窄，长列分配剩余宽度，按换行后最高的单元格决定整行高度。列宽参考表头及前 32 行，后续更长的文本换行。多列宽表保留局部横向滚动。旧版 Markdown 封面缓存按需更新。

PDF 原来把上下留白相加后居中，放大时页码覆盖了水平滚动条。现在明确从顶端留 24 pt，下方留 64 pt，保持默认阅读宽度。放大超过视口的页面仍可水平滚动。

## 渲染路径与开销

- MarkdownDocumentStore 在后台检查文件版本、合并并发请求，缓存最多 12 份解析结果。MarkdownPaperView 以 512 pt 纸宽和 408 pt 正文列为基准，使用 LazyVStack 按需显示文本。缩略图与返回图使用同一组块视图和 ImageRenderer。原先只按块间距估算固定的 54 块上限，当前依据视口高度、保守行高和块间距提前停止。返回时从首个可见块开始，预留整个首块被部分滚过的情况。
- PDF 封面由 DocumentThumbnailGenerator 按首页媒体框和旋转绘制。阅读由 PDFKit 连续显示，当前仍在主线程创建 PDFDocument。停止滚动 160 毫秒后用独立的 Core Graphics 文档预绘可见页，返回时核对视口，缓存不匹配则同步重绘。复杂文件首次打开及滚动中立即返回仍需单独测量。

| 同一批 512 px 样本 | 原版中位数 | 修订版中位数 |
|---|---:|---:|
| Markdown 解析 | 1.47 ms | 1.44 ms |
| Markdown 封面绘制及合成 | 41.14 ms | 18.71 ms |
| PDF 首页绘制 | 2.89 ms | 2.77 ms |

单独运行 ReadingRenderBaselineTests，连续执行 6 次，剔除每轮首次初始化，采用后 5 次中位数。直接调用渲染函数，跳过图库缩略图缓存。Markdown 取项目 docs/features.md 的固定副本（9,117 字节、51 块），在测试包内读取，解析计时不含文件读取。PDF 使用本机 /System/Library/ProductDocuments/ProductGuides/ENERGY STAR.pdf（29,663 字节，单页），计时包含打开文件。两个格式不作横向速度比较。PDF 的小幅差异不足以判定提速。

RealMarkdownReadingUITest 和 RealPDFReadingUITest 记录实窗。原版等候返回按钮，修订版等候文档完成显示且转场遮罩消失。自动化时间包含事件派发、应用空闲等待和轮询，不能作为首屏耗时。单页系统文件缺失时跳过该实窗用例。当前样本未覆盖扫描大册、峰值内存和连续滚动帧率。

## 回归结果

1,377 项 Swift Testing、21 项 XCTest 和 9 项实窗测试通过，覆盖真实文件、窄窗、长文档、表格横向滚动、选区与链接、缩放续读、跨格式切换和复杂 PDF 返回缓存。静态分析、扫描器自测与 11 项发布检查通过。
