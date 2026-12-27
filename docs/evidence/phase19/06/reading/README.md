# 文档阅读质感与性能

2026-12-27 · macOS 27.3.1 · Xcode 27.3 · Debug 隔离图库 · [上一轮转场](../documents/README.md) · [验证摘录](checks.txt)

## 窄窗与文字

在 690 × 500 窗口，阅读区高 448 pt。扣除纵向留白后有 368 pt。原先按整页高度适配，纸面宽约 260 pt。现在优先显示 512 pt 纸宽和系统 title3 常规正文（本机默认 15 pt），超出高度的部分通过竖向滚动阅读。缩略图与阅读器共用正文样式，旧 Markdown 缩略图按需重建。极窄区域先收窄两侧留白，再让文字换行，极窄时与封面的断行可能不同。

| 样本 | 放大 | 落位 | 滚动 | 返回 |
|---|---|---|---|---|
| [旧窄窗](../documents/markdown-narrow-landed.png)与新窄窗 | [打开](markdown-narrow-opening.png) | [新窄窗](markdown-narrow-landed.png) | [正文](markdown-narrow-scrolled.png) | [收起](markdown-narrow-closing.png) |
| 常规窗口 | [打开](markdown-opening.png) | [首页](markdown-landed.png) | [正文](markdown-scrolled.png) | [收起](markdown-closing.png) |
| 1,200 段编号正文 | [打开](markdown-long-opening.png) | [首页](markdown-long-landed.png) | [第 388 段](markdown-long-scrolled.png) | [同一位置](markdown-long-closing.png) |
| 每页 2,400 条三次曲线 | [打开](pdf-opening.png) | [第一页](pdf-landed.png) | [第二页](pdf-scrolled.png) | [同一位置](pdf-closing.png) |

## 处理开销

- Markdown 阅读器按索引惰性创建段落，记录屏幕附近的块坐标。封面和返回位图从首个可见块开始，按 14 pt 最小块间距推算，一次最多取 54 块。第 388 段之前的块无需再次排版。相同 URL 的并发解析合并，最多保留 12 份成功结果。
- PDF 仍由 PDFKit 原生连续显示。滚动间隔达到 160 ms 后，后台任务使用独立的 Core Graphics 文档预绘可见页。只缓存一份返回图，长边最多 2,048 像素。返回时核对页面编号、坐标、视口、倍率和底色。缓存未命中时同步绘制当前可见页，避免回到旧位置。
- 样本由 LongMarkdownReadingUITest、NarrowMarkdownTransitionUITest、MarkdownTransitionUITest 和 PDFTransitionUITest 生成。使用测试专用慢速动画观察页面交接。结果验证内容位置与工作量边界，未测真实用户文档的帧率、峰值内存或百分位耗时。超长单段、单一大型表格和立即退出时的复杂页仍需单独测量。

分轮通过 1,348 项 Swift Testing、21 项 XCTest 单元测试、5 项界面用例、静态分析和 132 项扫描器自测。PDFTransitionUITest 在第二页返回时断言 pdfReuse=true，确认命中预绘缓存。跨格式切换另由 MixedViewerSequenceTests 覆盖。
