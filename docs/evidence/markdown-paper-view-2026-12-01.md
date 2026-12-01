# Markdown 纸面排版渲染

- 日期：2026-12-01
- 范围：查看器内 Markdown（.md/.markdown）渲染，替换此前的 Quick Look 页面
- 状态：已实现并验证（未提交）

## 背景

P0 纸面画布把文档放进深色画布上的纸张卡片后，Markdown、Word、表格都还是由 Quick Look 渲染。
Quick Look 对 Markdown 固定返回正方形页面（此前缩略图修复已实测），既没有标题层级，也不便长时间阅读。
P1 的目标是让 Markdown 在应用内按文档排版渲染：标题、正文、列表、引用、代码块、表格、链接都排在同一张纸面上。

## 实现

| 文件 | 职责 |
| --- | --- |
| ImageGallery/Core/Document/MarkdownDocument.swift | 不可变 block 模型：标题、段落、代码块、引用、分隔线、列表（含任务复选框）、表格 |
| ImageGallery/Core/Document/MarkdownDocumentParser.swift | 无依赖的 Markdown 解析：ATX/setext 标题、软/硬换行、嵌套列表、fenced code、引用、表格对齐、行内强调/代码/链接 |
| ImageGallery/Core/Document/MarkdownDocumentStore.swift | 按 URL 缓存解析结果；读取与解析在后台 Task.detached 执行 |
| ImageGallery/Features/PhotoViewer/Views/Detail/DocumentPaperPage.swift | 共享纸张卡片：页形、边距、圆角、阴影；页内强制浅色纸面 |
| ImageGallery/Features/PhotoViewer/Views/Detail/Markdown/MarkdownPaperView.swift | 查看器内的 Markdown 页面：加载态、失败态、滚动与文本选择 |
| ImageGallery/Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift | block 渲染；标题/正文/列表/代码/引用/表格分别排版 |
| ImageGallery/Features/PhotoViewer/Views/Detail/DocumentCanvas.swift | Quick Look 页面改用共享纸面容器（行为不变，仅抽公共结构） |
| ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift | 文档分派：PDF → PDFKit 阅读列；Markdown → 应用内排版；其余 → Quick Look |
| ImageGallery/UI/DesignTokens/Typography.swift | 新增 documentTitle/documentHeading/documentSubheading/documentMinorHeading/documentCode 语义 token |

设计要点：

- 解析与渲染分离，解析结果不可变且 Sendable，读取与解析不占主线程。
- 纸面容器单一来源：Quick Look 页面和 Markdown 页面使用同一页形、边距、圆角与阴影，也统一了纸张比例。
- 页内固定浅色纸面：深色窗口下正文仍是白纸黑字，与 PDF/Quick Look 页面一致。
- 字体只使用语义 Typography token，跟随 Dynamic Type，并满足生产字体契约。
- 表格按分隔行决定左/中/右对齐；任务列表渲染为勾选框；代码块横向滚动、不折行。

## 验证

### 构建与测试

- ```xcodebuild ... build-for-testing```：**TEST BUILD SUCCEEDED**。
- 解析器单测 MarkdownDocumentParserTests：11 tests / 1 suite 全部通过（标题、setext、软/硬换行、嵌套列表、有序起始编号、任务复选框、代码块、引用+分隔线、表格对齐、CRLF/空文档、行内粗体/代码/链接）。
- 全量单测：1200 tests / 144 suites，2 个失败均为并行改造方的缩略图尺寸 WIP，与本次改动无关：
  - ImageGalleryTests/Presentation/Content/ContentViewModelInitTests.swift:75（thumbnailSize == 142.0）
  - ImageGalleryTests/Presentation/Settings/SettingsMigrationPolicyTests.swift:23（normalizedThumbnailSize(200) == 207）

### 仓库门禁

- run-static-analysis.py：PASS（localization-catalog 0 missing，含在 Markdown 渲染中未新增本地化键）
- release-gate.rb：All 11 release gates PASS
- python3 -m unittest discover -s scripts/tests -p 'test_*.py'：通过
- check-docs-links.py --quiet：通过
- git diff --check：通过

### 真机验证（隔离库，合成样例，窗口 1400x860）

| 检查 | 结果 |
| --- | --- |
| 深色查看器 | 标题、正文、表格、任务列表、嵌套列表、引用、行内样式、代码块均正确排版，纸张居中 |
| 滚动 | 滚轮可滚动整页，滚动条位于纸张内侧，内容不越过纸张边缘 |
| 工具栏 | 文档查看器无缩放/旋转/幻灯片按钮，仅分享、信息、更多 |
| 混合导航 | ← 从 Markdown（2/2）切到图片（1/2），→ 切回 Markdown；Esc 返回网格并保持选中 |
| 浅色外观 | 白纸、浅灰内容画布、白色工具栏，层级同样清晰 |

色值实测（窗口截图采样，0-255）：

| 外观 | 工具栏 | 内容画布 | 纸张 | 侧栏 |
| --- | ---: | ---: | ---: | ---: |
| 深色 | 30 | 13 | 255 | 39 |
| 浅色 | 255 | 229 | 255 | 245 |

截图见同目录：01-dark-markdown-page.jpg、02-dark-scrolled-page.jpg、03-light-markdown-page.jpg。

## 已知限制

- 支持项目实际使用的 Markdown 子集：标题、段落、列表/任务列表、引用、代码块、分隔线、管道表格、行内强调/代码/链接；嵌入图片、脚注、HTML、语法高亮暂不渲染。
- 解析结果按 URL 缓存，应用运行期间外部修改同一路径文件不会自动刷新，重新打开应用后生效。
- 链接由系统文本渲染提供点击行为，应用内不做内部链接跳转。

## 复现

构建：

```bash
xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-md-dd OTHER_SWIFT_FLAGS='-disable-sandbox' build-for-testing
launchctl unsetenv IMAGEGALLERY_UI_TEST
script -q /dev/null xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-md-dd OTHER_SWIFT_FLAGS='-disable-sandbox' test-without-building -only-testing:ImageGalleryTests/MarkdownDocumentParserTests
```

隔离 UI：

```bash
launchctl setenv IMAGEGALLERY_UI_TEST 1
open -n /tmp/ig-md-dd/Build/Products/Debug/ImageGallery.app --args \
  -uitest-storage-root "$HOME/Library/Application Support/ImageGallery/UITestRuns/88888888-9999-aaaa-bbbb-cccccccccccc" \
  -uitest-defaults-suite com.iridescent.ImageGallery.UITests.MarkdownPaper
```

浅色追加 `-uitest-appearance light`。结束必须退出应用、删除该 UUID 目录、defaults delete 对应 suite，并 `launchctl unsetenv IMAGEGALLERY_UI_TEST`（否则单测宿主会因无效 UI 测试存储配置退出）。
