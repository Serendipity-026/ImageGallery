# Markdown 与 PDF 阅读转场

2026-12-27 · NP-1906 · 修复[冻结基线](../freeze/README.md)后的文档交接缺陷。macOS 27.3.1，Xcode 27.3，Debug 隔离图库。[测试摘录](checks.txt)

## 阅读位置与页面几何

| 样本 | 打开中 | 阅读首屏 | 向下滚动 | 收起中 |
|---|---|---|---|---|
| Markdown 长标题与 35 段正文 | [打开](markdown-opening.png) | [落位](markdown-landed.png) | [滚动](markdown-scrolled.png) | [返回](markdown-closing.png) |
| Markdown 窄窗 | [打开](markdown-narrow-opening.png) | [落位](markdown-narrow-landed.png) | [滚动](markdown-narrow-scrolled.png) | [返回](markdown-narrow-closing.png) |
| PDF 蓝色首页与橙色第二页 | [打开](pdf-opening.png) | [落位](pdf-landed.png) | [第二页](pdf-scrolled.png) | [返回](pdf-closing.png) |

转场取样使用测试专用的 4 秒慢速模式，正式时长保持不变。截图用于核对文字断行、纸边和页序，无法证明所有设备逐帧无闪烁。

- Markdown 缩略图和阅读器使用 512 pt 纸面、408 pt 正文列。滚动条占用右侧留白。阅读器保留文本选择与延迟加载，收起时按当前滚动偏移绘制可见区域。窄窗会等比缩小文字。
- PDF 缩略图与返回画面共用首页或可见页的媒体框、旋转和白色纸面绘制。阅读仍用 PDFKit 连续滚动。打开时用 PDFView 的页面坐标换算实际可见区域，保留顶部并裁切超出视口的部分。返回时按所见页面重绘，接近网格才过渡到封面。原生滚动条、选中文本高亮和临时批注不属于静态页内容。
- 交接等待文档布局及一次显示回调，隐藏窗口设有限时回退。回调覆盖显示周期，PDFKit 异步瓦片仍可能延后绘制。仅更新 Markdown 和 PDF 的磁盘缩略图键。其他文件沿用原缓存。
- 继续留意超长 Markdown 收起时的同步排版开销、复杂矢量 PDF 和特殊字体。实窗样本未覆盖加密文件、批注密集文件或极大文档。

## 复跑

从项目目录执行。用例生成内容，不访问用户图库。

```sh
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/DocumentPaperAspectTests \
  -only-testing:ImageGalleryTests/PhotoViewerSharedTransitionStateTests \
  -only-testing:ImageGalleryUITests/MarkdownTransitionUITest \
  -only-testing:ImageGalleryUITests/NarrowMarkdownTransitionUITest \
  -only-testing:ImageGalleryUITests/PDFTransitionUITest
```
