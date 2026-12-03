# ImageGallery · 前端审美与体验审查（第一轮：P0）

- 日期：2026-12-02
- 范围：macOS App 主窗口 / 设置 / 查看器 / 内嵌面板 + 浏览器扩展 popup
- 方式：真实构建运行截图 → 逐张描述 → 像素级取色算对比度 → 源码定位行号 → modern-web-guidance 检索 9 组 → 出方案
- 状态：**审查结论 + P0 落地记录**。P0 表内项已按确认实施；P0-6 侧栏焦点环按用户要求取消，属已知取舍；P0-8/9/10 扩展项也已落地。后续 P1 记录见 [ImageGallery-mainwindow-polish-plan-2026-12-03.md](ImageGallery-mainwindow-polish-plan-2026-12-03.md)。

---

## 0. 读之前需要知道的三件事

**1）这个项目不是 Web 应用。**
ImageGallery/ImageGallery/ImageGallery 是 648 个 .swift 的 SwiftUI + AppKit 应用；BrowserExtensions/Chrome 与 BrowserExtensions/Safari 才是 HTML/CSS/JS。
所以 modern-web-guidance 里那些**平台特性**建议（<dialog>、container queries、scroll-driven animations、light-dark()、container-type）我不会硬套到 App 上；但它携带的 **WCAG 2.2 与交互准则**（对比度、目标尺寸、焦点可见、可访问名称、悬停显形）是跨平台的，App 和扩展都适用。**P0 全部用这类可验证条款**，所以每条都能用截图/取色/行号复核。

**2）指南库里没有「相册类产品调性」条目。**
我搜了 visual design、user experience、gallery、photo library，返回的都是实现类条目（card、css-layout、optimize-image-priority）。所以第 2 节「该有什么调性」是我用 frontend-design 的设计维度 + 同类产品通行做法推出来的，**不是指南原文**，我在那一节标注了出处。

**3）P0 的判定线（先说清，免得争议）：**
- 文字对比度 < 4.5:1（正文/标签）或 < 3:1（大字、图标、控件边界）→ P0
- 可点区域 < 24×24 CSS pt（WCAG 2.2 AA，2.5.8）→ P0
- 键盘焦点无可见指示，或焦点指示对比 < 3:1（2.4.7）→ P0
- 可访问名称为空 / 无信息量（1.1.1）→ P0
- 其余（层次、间距、字体、动效、色彩倾向）→ P1/P2，第二轮再说

> 关于 44pt：Apple HIG 的 44×44 是 **iOS 触摸**标准；macOS 指针目标的通行下限是 28×28（工具栏/侧栏行），WCAG 2.2 AA 的硬线是 24×24。所以本报告用 **24×24 判 P0**，把 28 作为「macOS 上更舒服」的推荐值，不当硬伤。

---

## 1. 我实际看到的

构建：xcodebuild -scheme ImageGallery -configuration Debug，追加 OTHER_SWIFT_FLAGS='-disable-sandbox'（宏 Model() 的 swift-plugin-server 在沙箱下会返回 malformed response，必须关沙箱——这是环境问题不是代码问题）。产物直接 open，窗口 1400×860 @2x。
扩展：headless Chrome 以 --window-size=380,620 --force-device-scale-factor=2 渲染真实 popup.html（stub 掉 chrome.* API，注入 6 张候选图）。

### 1.1 逐张

| # | 截图 | 我看到的 |
|---|---|---|
| 1 | docs/evidence/chrome-toolbar-panels-2026-12-02/main-light.png | 浅色主窗口。左 260pt 侧栏 #FBFBFA，选中行是**暖棕实心块 #AD7758 配近黑字**（不是白字），行右对齐计数；分组标题「素材库/文件类型/整理/项目」是 11px 灰。右侧画布 #F5F5F3，标题「全部素材 / 共 3 项」13px。三张渐变 fixture 缩略图，**图下固定一排：一个白色小方块 + 五个灰点**（色标 + 评分），点在 110pt 宽的元数据行里只有 4px 大。顶栏一长串 28×28 图标，铃铛带红色数字徽标。 |
| 2 | main-dark.png | 深色同结构。侧栏 #2E2E2D、画布 #242423，选中棕提亮到 #BF8A6A 仍是近黑字。未选中标签/图标/计数明显发闷；**评分点基本消失了**（4px 深灰点压在深灰底上）。 |
| 3 | main-light-inactive.png | 窗口失焦态。交通灯变灰、工具栏图标整体降透明度——降得比 macOS 原生狠，几乎不可读。 |
| 4 | settings-light.png | 设置窗 820×600。左栏自绘（通用/图库/查看/浏览器），选中「通用」是棕底近黑字；右栏三组「日常偏好 / 默认行为 / 恢复设置」，每行 = 标题 + 11px 灰说明 + 右对齐控件。语言下拉、外观三态分段（**选中的「浅色」是棕底**）、网格显示方式、默认排序。底部「恢复全部为默认」红字浅底。 |
| 5 | filter-light.png | 右侧内嵌「筛选」栏，chrome 底 + 1pt 左分隔。标题「筛选」+ 右上**系统蓝的「完成」**（bordered small）。形状三个复选框（约 14px），最低评分行「全部」（**也是系统蓝**）+ 五个浅灰空心星（约 13px）。整栏没有「应用/重置」的明确节奏。 |
| 6 | viewer-inspector-light.png | 查看器。顶部「‹ 2026年12月2日 · 1/3」。右侧「详情」栏：备注 textarea、基础信息（文件名/拍摄时间 chip/尺寸/比例/大小）、相册标签四个下拉、文件位置（等宽路径中段截断 + **系统蓝的「在 Finder 中显示」**）。画布右缘有半透明圆形「下一张」。 |
| 7 | zoom-slider-light.png | 工具栏局部：↑↓、−、滑轨（3pt 轨道 + 12pt 深色 thumb）、+、ⓘ。放大后能看到滑轨未填充段偏浅。 |
| 8 | zoom-slider-dark.png | 同上深色，轨道比浅色版更难辨。 |
| 9 | batch-inspector-light.png | 批量面板，结构与详情栏一致。 |
| 10 | docs/evidence/p0-audit-2026-12-02/extension-popup-380x620@2x.png | 扩展 popup 真实渲染（380×620 @2x）：顶部 9px 极淡 eyebrow「IMAGEGALLERY / COLLECT」→ 20px 标题 → 灰 subtitle → 右上 34×34 圆角刷新 → 分隔线 → 「图片预览 / 已选 6/6」→ 11px 灰提示 → **3 列方形缩略图**（选中态是 2px 蓝描边 + 右上 20px 蓝色✓圆牌）→ 两个**同款深蓝通栏按钮**「保存当前网页」「保存到 ImageGallery」上下堆叠 → 中间夹一行「取消全选 · ☑ 优先较大图片」→ 底部 10px 极淡 footnote。 |
| 11 | /tmp/popup-dark.png | 本想验证暗色，但 --force-dark-mode 在这个 Chrome 版本没生效（两张图哈希完全一致），**暗色结论只能靠 CSS 代码**，我不拿它当证据。 |

### 1.2 把 11 张放一起，看到 4 个共性

1. **灰阶承担了太多层级。** 说明文字、日期、计数、列头、分组标题全是同一个 11px 灰（≈4.1:1），于是「层级」只能靠"再淡一点"表达——而再淡就不达标了。
2. **元数据行是装饰，不是控件。** 4px 圆点 + 14px 白方块，视觉上是符号；用户看不出能点，也点不中（18×24 / 16×24 / 13×13）。
3. **两种强调色同屏。** 侧栏/选中/分段是暖棕，而「完成」「在 Finder 中显示」「筛选星」是系统蓝/系统黄。暖棕的意图（纸感）被系统蓝打断。
4. **「未设置」状态比「已设置」更响。** 列表里未评级的行是 5 个点，已评级是 3 实心 + 2 点——但实心星用的是文字黑（不是黄），跟筛选面板的黄星又不是一套。同一件事三种画法。

---

## 2. 定基调

### 2.1 它现在像什么

**一只装了暖色皮肤的系统控件箱。**

- 骨架是 Photos.app（侧栏 + 网格 + 检查器 + 内嵌面板），皮肤是暖纸（#FBFBFA / #F5F5F3）+ 暖棕（#AD7758），这一层做得对，也确实是项目在往"有温度的相册纸"走；
- 但一按下去就露出系统零件：Assets.xcassets/AccentColor.colorset/Contents.json 是**空的**（只有 {"idiom":"universal"}，没有颜色值），所以 .tint(settings.appAccentColor.color) 在默认 .system 分支上解析成 Color.accentColor → **系统蓝**（UI/Models/AccentColor.swift:54、App/AppPresentationEnvironment.swift:15）；而侧栏棕是 SidebarAccent 的另一套体系。于是「完成」「在 Finder 中显示」「筛选选中」都是蓝的。
- 层次靠"把字调灰"：InkPalette.secondary 只有一个灰（0.483），textTertiary 再乘 0.72 —— 三个层级其实是"一个灰 + 它的半透明"，而最淡那级只有 **2.5:1**（见 §4 P0-1）。

### 2.2 它应该像什么

**一个"暖灰纸 + 单一暖棕强调"的安静工作台。**

| 维度 | 现在 | 应该 |
|---|---|---|
| 强调色 | 暖棕（自绘 chrome）+ 系统蓝（控件）+ 系统黄（评分）三套 | **一套**：暖棕做所有强调；系统蓝只允许出现在系统对话框和语义链接（并且要够深） |
| 文字层级 | 主 14.8:1 / 次 4.1:1 / 三级 2.5:1 —— 第三级不可读 | 主 ~15:1 / 次 **≥4.6:1** / 三级只用于**装饰性**信息（分组标题、脚注）且 ≥3:1；真正的说明文字不许用三级 |
| 元数据 | 4px 圆点 + 14px 白块（装饰） | 11pt 空心星 / 11pt 描边色块（控件），24×24 落点 |
| 密度 | 工具栏 13pt 图标挤在 28×28 里，画面留白却很大 | 保持紧凑，但**一屏只留一个视觉重音**（照片），chrome 退到背景 |
| 记忆点 | 无。做对了但没有"这一个细节好看" | 需要 1 个克制的签名细节（P1 给方向，见 §6） |

一句话对比：**现在是「系统控件外面套了一张暖色纸」，应该是「一张暖色纸上的少量暖棕控件」。**

（这一节的判断来自 frontend-design 的五个维度——tone / typography / color commitment / spatial composition / detail；「该有的调性」部分是我的行业判断，不是指南原文，因为指南库没有品类调性条目。）

---

## 3. 指南落点：当前写法 → 推荐写法

一共检索 9 组（要求 ≥6）。每组都给出「当前写法（含行号）→ 推荐写法」，并说明是否需要改。

### 3.1 对比度 / 颜色（color 条目）

- 当前：UI/DesignTokens/InkPalette.swift:41-43 浅色 secondary (0.483, 0.479, 0.469)，在 chrome #FBFBFA 上 **4.13:1**、在 canvas #F5F5F3 上 **3.91:1**；Base+Surface.swift:79 textTertiary = secondary × 0.72 → **2.5:1**。
- 推荐：secondary 压到 (0.440, 0.436, 0.427) ≈ **4.6 / 4.8:1**（保留暖灰倾向，不改成中性灰）；tertiary 不再参与正文，只用于 ≥13px 的装饰标签且不得低于 3:1。
- 依据：WCAG 1.4.3；指南 color 条目「组件边界与状态 3:1，focus ring 也算状态」。

### 3.2 焦点可见（natural-interactions / accessibility §5）

- 当前：UI/Components/Sidebar/SidebarKeyboardNavigation.swift:13-15 对整列 .focusable() 后立刻 .focusEffectDisabled()，**没有任何替代焦点样式**；行本身 .focusable(false)（SidebarRow.swift:74）。→ Tab 进侧栏后是"隐身"的。
- 推荐：要么去掉 focusEffectDisabled 用系统环，要么自绘 RoundedRectangle(cornerRadius: 6).stroke(ink, lineWidth: 2).padding(-3)——**对比必须 ≥3:1**。指南原话：不得移除原生焦点轮廓，除非提供 ≥3:1 的替代。
- 依据：WCAG 2.4.7 + 指南 natural-interactions（:focus-visible + 2px outline + outline-offset）。

### 3.3 目标尺寸（accessibility §5 / 2.5.8）

- 当前：网格评分每颗 18×24（NativePhotoCollectionItem+Layout.swift:70-83）、列表每颗 16×24（PhotoListView.swift:101）、筛选星**没有 frame**、只有字形大小 ≈13×13（FilterPanelView.swift:220-223）。
- 推荐：统一 ≥24×24；列表 5 颗 = 120pt，PhotoListView.swift:116 的列宽 88 → 120；筛选星加 frame(width: 24, height: 24)。
- 依据：WCAG 2.5.8 AA「24×24 CSS px」。

### 3.4 暗色模式（dark-mode）

- 当前：扩展 BrowserExtensions/Chrome/popup.css:4 写死 color-scheme: light，:11 写死 background: #fbfaf7，没有 prefers-color-scheme 分支；而 App 本体是有暗色的。→ 系统在深色时，扩展 popup 是一块刺眼的白。
- 推荐：<meta name="color-scheme" content="light dark"> + :root { color-scheme: light dark }，颜色用分离的原始变量 + light-dark()；滚动条用 scrollbar-color。
- 依据：指南 dark-mode（meta 防 FOUC；color-scheme 必须放 :root 而不是 body）。
- 结论：**要改**（P1，不影响可访问性，故不进 P0 表）。

### 3.5 对话框（dialog）

- 当前：App 内 .alert( 17 处、.sheet( 11 处（ImageGalleryApp+Body.swift:61,83,102、MainWindowSheets.swift:42,66,82,104,157、MainWindowBatchDialogs.swift:29,43,57,71），全部是 SwiftUI 原生模态；焦点移入/限制/归还、ESC、遮罩都由 macOS 负责。
- 推荐：**不改**。指南 Rule 1 明确要原生 <dialog> + showModal() 而不要自造 role/trap；SwiftUI 的 .sheet/.alert 是同一语义的原生实现。
- 结论：**已正确**——写在这里是为了说明我查过、不是没看。

### 3.6 动效 / 减少动效（motion）

- 当前：UI/DesignTokens/Animation.swift:45 的 Animations.resolved(_:reduceMotion:) 让全部 token 在 reduce 时返回 nil；扩展 popup.css:49 用 prefers-reduced-motion: reduce 把 transition 归零。
- 推荐：**不改**。指南强调两点——不能全局 animation-duration: 0.01ms（那会把「动效」变成瞬间跳变，且可能停在中间状态）；关动效必须保证末态可见。当前写法（直接给 nil）属于"完全不要动效"的正确做法。
- 结论：**已正确**。

### 3.7 文字缩放（respect-os-text-scale）

- 当前：App 侧全部走 Typography（Typography.swift:20-92）的语义字体（.title2/.body/.caption），Dynamic Type 天然可用——不是我担心的问题。扩展侧全是 px 写死：9px（eyebrow）、10px（footnote）、11px（count/message）、12px（subtitle）。
- 推荐：扩展改为 rem + 无单位 line-height，容器用 min-height 而不是 height；可选 <meta name="text-scale" content="scale">（目前仅 Chrome/Edge 146+ 支持，Safari/Firefox 忽略，属优雅降级）。
- 结论：App **已正确**；扩展是 **P2**（popup 固定 380px，收益有限，但 9/10px 字号本身偏小，见 P0-8）。

### 3.8 卡片语义（card）

- 当前：扩展缩略图用 <button> + aria-pressed + img.alt=""（popup.js:28），选中态用 ::after 描边——**结构和语义都对**。
- 但可访问名是「图片 N」（popup.js:27），20 张图就是「图片 1…图片 20」，屏幕阅读器用户无法区分。scanner.js:327 只返回 {url, alternateURL, kind}，没有 alt/标题可用。
- 推荐：用 URL 的末段文件名 + 序号，例如「选择 image-6.jpg（第 7 张，已选中）」；更好的做法是让 scanner 带上 alt 或页面标题。
- 依据：WCAG 1.1.1 + 指南 card（内容图要有替代文本，装饰图才 alt=""）。
- 结论：**要改**（P0-10）。

### 3.9 悬停才出现的控件（natural-interactions）

- 当前：侧栏分组「+」按钮 hover 才 opacity 1（PhotosSidebar+SectionHeader.swift:66-75），但**focus 时也会显形**。
- 推荐：**不改**。指南要求 hover-only 操作必须在 :focus-within 也出现、且在 @media (hover: none) 默认可见——当前代码两点都满足。这是一条"看起来该报、实际合规"的点，列出来免得你按错清单返工。

---

## 4. P0 问题表

> 行号按当前工作树。改动量：S ≈ 1-2 处局部；M ≈ 1 个组件 + 3-5 处调用点；L ≈ 跨模块。

| # | 优先级 | 位置 | 现状 | 问题 | 建议做法 | 依据 | 改动量 |
|---|---|---|---|---|---|---|---|
| P0-1 | P0 | UI/DesignTokens/InkPalette.swift:41-43（消费方 Base+Surface.swift:76,79） | 浅色 secondary (0.483, 0.479, 0.469)；textTertiary = 它 ×0.72 | 正文级灰字 **4.13:1**（chrome）/ **3.91:1**（canvas），不达 4.5；三级 **2.5:1**。而它被用于设置说明、列表日期/大小、侧栏分组标题、面板 section header | secondary 改 (0.440, 0.436, 0.427) → **4.6 / 4.8:1**（保留暖灰）；textTertiary 降级为"仅装饰"并在注释里写死用途，不得用于说明文字 | WCAG 1.4.3；指南 color | S（1 行 + 5 屏目检） |
| P0-2 | P0 | Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:52-55；UI/DesignTokens/Typography.swift:85 | 未评 = circle.fill pointSize **4** + .secondaryLabelColor | 4px 圆点在 110pt 行里等于噪点，且等效 **1.82:1**；用户看不出"这里能评分" | 未评改 star（空心）11pt，色用新的 textSecondary；与已评的 star.fill 同尺寸，视觉上"一排五颗星" | WCAG 1.4.3 / 1.4.11 | S（2 行） |
| P0-3 | P0 | NativePhotoCollectionItem+Layout.swift:70-83；PhotoListView.swift:101,116；FilterPanelView.swift:220-223 | 评分点击区：网格 18×24、列表 16×24、筛选 ≈13×13 | 宽度全部 <24（2.5.8 硬线），筛选那颗几乎点不中；三个地方三种尺寸 | 统一 24×24（列表 5 颗 = 120 → 列宽 88→120；筛选星加 frame） | WCAG 2.5.8 | S（3 处） |
| P0-4 | P0 | UI/Components/FilterPanelView.swift:221 | 选中星 .foregroundStyle(.yellow) | 系统黄 #FFCC00 在浅画布上 **1.38:1**，选中/未选几乎分不清 | 已评用品牌棕实心星（#AD7758 对画布 **3.46:1**）或主墨色实心星；未选 textSecondary。顺带把 Surface.ratingFilled 从 systemYellow 改掉（Base+Surface.swift:94），一次修掉网格/列表/筛选三套画法 | WCAG 1.4.11；指南 color | S（2 行 + 1 token） |
| P0-5 | P0 | FilterPanelView.swift:69-76；Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift:194-198 | 「清除/完成」.bordered + .controlSize(.small)；「在 Finder 中显示」.buttonStyle(.link) | 系统蓝 #007AFF 在奶油底 **3.9:1**（文本不达 4.5）；small 控件高 ≈20（<24）；且是**第二套强调色** | 面板动作用暖棕实心/描边按钮（InkPalette），controlSize(.regular)；链接改成品牌蓝并加下划线，或改按钮 | WCAG 1.4.3 + 2.5.8；frontend-design「单一强调色」 | M（3 处 + 1 token） |
| P0-6 | P0 | UI/Components/Sidebar/SidebarKeyboardNavigation.swift:13-15 | .focusable() 后 .focusEffectDisabled()，无替代样式 | 键盘用户 Tab 到侧栏后**没有任何视觉提示**，只能盲按 ↑↓ | 去掉 focusEffectDisabled，或自绘 ≥3:1 的 2px 环；行保持 .focusable(false) 没问题（列表语义），但**列**必须有环 | WCAG 2.4.7；指南 natural-interactions | S（1 处 + 截图验证） |
| P0-7 | P0 | Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView+Toolbar.swift:48-53 | 徽标 = 白字 12pt bold + Surface.destructive(systemRed) 胶囊 | 白 on #FF3B30 = **3.55:1**（深色模式 3.41），不达 4.5 | 浅色底改深红 #B42318 + 白字（**6.6:1**）；深色底用亮红 #FF6B61 + 近黑字（**5.5:1**）；或去掉填充、红点 + 墨色数字 | WCAG 1.4.3 | S（1 处 + 1 token） |
| P0-8 | P0 | BrowserExtensions/Chrome/popup.css:8,14,25,41,47 | --muted #7c8387(3.69)、eyebrow #899194(3.08)、footnote #a4aaa7(2.26)、.original #6f777b(4.37)、disabled #8d9897 on #d9dfdd(2.20) | 四级灰字全部低于 4.5；最淡的 10px 脚注只有 2.26 | 统一收到 #5f676b（对 #fbfaf7 **5.5:1**）；disabled 文本改 #575f62（对 #d9dfdd **4.9:1**；WCAG 对禁用态有豁免，但 2.2 是看不清）；字号 9/10 → 11 | WCAG 1.4.3 | S（5 行 CSS） |
| P0-9 | P0 | popup.css:40（.text-button）；popup.html:22-28 | 「全选/取消全选」padding:3px 0，总高 ≈20；「优先较大图片」复选框 13px | 两个可点元素都 <24 高 | .text-button 加 min-height: 24px、padding: 2px 4px；复选框所在 label 整行可点（已是 label 包裹，加 padding: 6px 0 把行高撑到 ≥32） | WCAG 2.5.8 | S（2 行） |
| P0-10 | P0 | popup.js:27（数据源 scanner.js:327） | aria-label = 「图片 N」 | 20 张缩略图的可访问名无信息量，无法区分（1.1.1） | 用 URL 末段文件名 + 序号：「image-6.jpg（第 7 张，已选中）」；能改 scanner 的话带上 alt/页面标题更好 | WCAG 1.1.1；指南 card | S（1 处，可选 +1 字段） |

### 4.1 每条怎么验收（改完自己就能核）

| # | 验收 |
|---|---|
| P0-1 | 取 5 个代表屏，用取色器量灰字与底色的对比，全部 ≥4.5；textTertiary 只允许出现在分组标题这类装饰位置 |
| P0-2 | 网格视图下不放大也能看出"五颗星"；深色模式同样 |
| P0-3 | 用 Accessibility Inspector 读三个评分控件的 frame，均 ≥24×24 |
| P0-4 | 筛选面板选中 3 星，截图取色：选中星与画布 ≥3:1，且与未选星可区分 |
| P0-5 | 面板里不再出现蓝色；small → regular 后按钮高 ≥24 |
| P0-6 | 按 Tab 进侧栏后截图：能看到环；VoiceOver 仍能读出行 |
| P0-7 | 徽标取色 ≥4.5（浅/深各一次） |
| P0-8/9/10 | 扩展用 headless 重渲染 + 取色；#count / footnote ≥4.5；Tab 遍历时能读出文件名 |

---

## 5. 看过但**判定不是问题**的（别按错清单返工）

1. **侧栏「+」hover 才显形** —— focus 时也显形，符合 2.1.1 / 1.4.13。
2. **详情栏关闭按钮 X 是 24×24**（PhotoInfoInspectorView.swift:73-85）—— 刚好达 2.5.8 线，不建议再缩。
3. **色标白块的描边** —— PhotoColorLabelPresentation.swift:41-57 用 secondaryLabelColor 1px 描边，等效 ≈3.9:1，边界达标（"白方块看不见"这个说法不成立：我原本怀疑，量完否掉了）。
4. **所有 alert/sheet 是原生** —— 焦点与 ESC 由系统负责，dialog 指南这条是"已正确"。
5. **reduceMotion 全覆盖** —— 86 处 reduceMotion + Animations.resolved，不需要补。
6. **App 用语义字体** —— Dynamic Type 天然可用，不是文字缩放问题。
7. **扩展 .image 的焦点环** —— outline: 2px #527b9d + offset，合规，别动。

---

## 6. 第二轮（P1/P2）预告，先不动手

只列方向，等 P0 落地后再逐条量：

**P1（质感）**
- 单一强调色收口（系统蓝/黄退场后，暖棕要怎么在选中、链接、评分三处保持同一"力度"）；
- 灰阶重新分层：现在 11px 灰同时当说明/日期/列头/分组标题，需要拆成"说明 13px"和"标签 11px semibold"两种角色；
- 网格没有文件名——三张图长得一样时用户无法区分（截图里能直接看到）；
- 工具栏 13pt 图标 + 28×28 挤在一条，与右侧大片空白形成失衡；
- 面板标题栏的「筛选 / 完成」节奏（现在是标题 + 右上按钮，缺少分组层级）；
- 记忆点方向（二选一，需要你拍板）：① 卡片 hover 时文件名从底部浮出 + 轻微上浮；② 侧栏分组的细线 + 选中行左侧 3px 棕条。

**P2（细节）**
- 扩展 px → rem；light-dark() 做暗色；popup 两个同款通栏按钮的主次（现在「保存当前网页」和「保存到 ImageGallery」视觉完全同权）；
- 视图切换 / 排序的过渡动画（现在应该是瞬时切换）；
- 空状态与「共 0 项」的文案层级。

---

## 7. 建议执行顺序

1. **P0-1**（token 一行，影响面最大，先做，后面所有取色都基于它）；
2. **P0-2/3/4**（评分体系三连，改完一起截图，因为它们是同一处视觉区）；
3. **P0-5**（强调色收口，会碰到按钮样式，改完看设置/筛选/详情三屏）；
4. **P0-6**（侧栏焦点，独立）；
5. **P0-7**（徽标，独立）；
6. **P0-8/9/10**（扩展一屏，一起改一起截图）。

每档做完我会把改动点 + 前后对比截图给你，再动下一档。

---

## 8. 落地记录

### 8.1 P0-1 已落地（2026-12-02）

**改动（唯一一处，1 行）**

    ImageGallery/ImageGallery/UI/DesignTokens/InkPalette.swift:41-43
    light 分支  0.483, 0.479, 0.469  →  0.420, 0.416, 0.408

increaseContrast 分支（0.330）与 dark 分支（0.698）均未动。

**为什么是 0.420 而不是 0.460/0.440**

侧栏未选中行在指针悬停时是 6% 黑底叠加（SidebarStyle.swift hover 0.06），所以只算静态白底会低估门槛：

| secondary | chrome 白底 | canvas #F5F5F3 | hover 6% 黑 | pressed 10% 黑 | 判定 |
| --- | --- | --- | --- | --- | --- |
| 0.483（改前） | 4.13 | 3.91 | 3.62 | 3.30 | 全不达 4.5 |
| 0.460 | 4.49 | 4.25 | 3.93 | 3.58 | 静态擦边、悬停不达 |
| 0.440 | 4.83 | 4.57 | 4.23 | 3.86 | 悬停掉线 |
| **0.420（已采用）** | **5.21** | **4.93** | **4.56** | 4.16 | 静态+悬停都过 |
| 0.410 | 5.41 | 5.12 | 4.74 | 4.32 | 更稳，但灰偏重 |

连带自动变化：textTertiary = secondary×0.72（2.58 → 2.98，仍低于 4.5，但该 token 只用于 1 处正文外的弱提示）；ratingUnfilledLight = ×0.5（1.82 → 2.00，空星不靠颜色区分，见 P0-2）。

**影响面（已核实）**：InkPalette.secondary 直接引用 9 处；textSecondary 102 处（列表日期/大小/文件类型列、设置行说明、详情面板值、筛选分组标题等）。

**怎么验证的**：系统处于深色，应用外观在 App 内覆盖。通过辅助功能树进入「设置 → 外观 → 浅色」切换（AXRadioButton 5），随后用两份二进制各截一次同视图：`/tmp/ig-before-dd`（回滚 token）与 `/tmp/ig-review-dd`（修复后），窗口同为 1400×860@2x、同为浅色列表/网格。

**证据**（docs/evidence/p0-audit-2026-12-02/）

- p01-before-list-1400x860@2x.png / p01-after-list-1400x860@2x.png
- p01-before-grid-1400x860@2x.png / p01-after-grid-1400x860@2x.png
- p01-token-comparison.png（四段式对比：列表列、2× 放大、网格文件名、真字号并排）

**观察**：11px 灰字的变化在整幅截图里几乎看不出来（4.13 → 5.21 是"刚好够读"的差别），在 2× 放大与真字号并排里明显。这类 token 级修复的价值是"从此不再违规"，不是"一眼变好看"。

### 8.2 新发现（验证时看到，原表未列）：P0-11 列表选中行的次级文字在蓝底上不可读

**位置**：Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:71-126（大小/日期/文件类型列用 Surface.textSecondary；评分的空星用 secondaryLabelColor）

**现象**：列表里选中一行后，整行是系统蓝 #2962D9（采样自截图 agc.png 选中行），文件名是白字（4.97:1，达标），但大小、日期、评分点、文件类型仍是灰字——#6B6A68 在 #2962D9 上只有 **1.07:1**，等于消失。截图里那一行的 "11 KB / 2026/11/5 12:03 / ★ / MD" 几乎是幽灵。

**为什么原表漏了**：P0 初查时列表处于深色且无选中行；浅色 + 选中态才暴露。

**建议**：选中行不使用灰色层级，改为"白色 + 字号/字重层级"——文件名 white 13px medium，元数据 white 11px（4.97:1 全部达标）；或者用 SwiftUI 的 `.selectionDisabled`/环境值读取选中态统一切前景色。不要用 white.opacity(0.8)（合成后约 3.9:1，仍不达 4.5）。

**依据**：WCAG 1.4.3 正文 4.5:1；modern-web-guidance「color」条目对状态色与文本色的成对约束；「natural-interactions」要求状态反馈不牺牲可读性。

**改动量**：小（一个视图内 3-4 处 foregroundStyle 条件化）。

### 8.3 P0-2/3/4 落地记录：评分控件、选中态与命中区

**改动文件（7 个代码文件）**

| 文件:行 | 改动 |
| --- | --- |
| Assets.xcassets/AccentColor.colorset/Contents.json | 空壳 → sRGB #8A5A3C（深暖棕），让 Color.accentColor 不再落到系统蓝 |
| UI/DesignTokens/Typography.swift:85 | tableRatingEmptyIcon 4 → 7 |
| UI/DesignTokens/Layout+LayoutMetrics.swift:31 | tableRatingColumn 72 → 120 |
| Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:71-137 | 选中行元数据改白字；评分星 16×24 → 24×24；列宽用 token |
| UI/Components/FilterPanelView.swift:203-228 | 「全部」与五颗星改 Surface.textPrimary（墨色），加 24×24 命中区 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift | 新增 ratingCompactButton 子视图与复用重置 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:48-96 | 点尺寸 11/7；updateCompactRating（"未评"/"3★"）；showRatingMenu 弹出 0-5 分菜单 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:73-97 | 24pt 命中，窄格（ratingWidth<24）切紧凑显示，宽屏 5×24 右对齐 |

**验证（浅色、实拍）**

- 110pt 最窄档：紧凑控件实测 AX bounds 48×26，标题「未评 / 3★ / 4★」；175pt 档五颗星每个命中 24×24（AX 宽 26 含焦点环外扩）。
- 列表选中行：整行暖棕 #6C482F，文件名/大小/日期/文件类型全部纯白（8.06:1），已评星纯白，未评点 white@0.8 合成约 5.85:1。改前灰字/灰点在棕底上是 1.49:1、墨星 2.28:1。
- 筛选面板：只完成代码级修改，未能实拍（工具栏按钮无快捷键、主窗口 AX 树持续 STALE_SNAPSHOT、坐标点击未命中）。留待人工点开确认。

**证据**：p234-list-selected-brown.png、p234-list-selected-rating-zoom.png、p234-grid-compact-110.png、p234-grid-stars-175.png

**过程中值得记住的两点**

1. 改完必须 pkill -9 再启动。osascript quit 返回 0 但进程未退，旧 dylib 继续渲染，一度误判"改了没生效"。
2. 选中行的问题比原表更严重：不只是元数据失读，评分星本身在棕底上也只有 2.28:1（已评）与 1.49:1（未评），等于整列消失。已一并改为白色层级。


### 8.4 P0-2/3/4 第二轮：18pt 紧排、按卡片宽度决定、选中色收口

**起因**：m01448 的三条反馈——(1) 五颗星还是「N★」应按卡片当前宽度判定，宽窗口下 110pt 档也应放得下五颗星；(2) 星与星间距太大；(3) 列表选中色应与侧栏一致，或更淡。

**1. 星间距与紧凑判定**

| 文件:行 | 改动 |
| --- | --- |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:76 | `ratingPitch: CGFloat = 18` |
| 同文件:85 | `usesCompactRating = availableRatingWidth < 5 * ratingPitch`；`availableRatingWidth = max(0, metadataWidth - 18)`，`metadataWidth = min(canvasBounds.width, 140)` |
| 同文件:86-92 | 五颗星按 18pt 排；紧凑按钮宽 `min(46, max(18, metadataWidth - 18))`，右对齐 |
| Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:113 | 列表每颗星 `frame(width: 18, height: 24)` |
| UI/DesignTokens/Layout+LayoutMetrics.swift:32 | `tableRatingColumn = 90` |

判定输入是 `thumbnailCanvasView.bounds.width`（卡片实际宽度），不是缩放档位。5×18 + 18（色标）= 108 ≤ 110，所以最小 110pt 卡片只要宽度够也显示五颗；只有卡片 < 108 才退成「N★」。

实测：窗口 1400×860、8 列时每格约 160pt，全部五颗星；紧凑态只在窄窗口出现。

**2. 列表选中态**

- PhotoListView.swift:32-34 读取 `controlActiveState`；:180-185 `selectionForeground` 返回 key → 白、非 key → 墨；:46 / :79 / :89 / :140 名称、大小、日期、文件类型统一走它；:105-110 实心星白、空点 white@0.8。
- AccentColor #B77452（= SidebarAccent.lightNSColor）让 Table 选中底从系统蓝变暖棕；AppKit 绘制时压暗约 16%，实测 #956144。

| 状态 | 底色 | 前景 | 对比度 |
| --- | --- | --- | --- |
| 侧栏选中 | #AD7758 | #151413 | 4.87 |
| 列表选中（key） | #956144 | 白 | 5.19 |
| 列表选中（失焦） | #DCDCDC | #151413 | 11.19 |
| 改前失焦 | #DCDCDC | 白 | 1.37（消失） |

**3. 为什么没有和侧栏一模一样**

要让系统压暗后正好等于 #AD7758，AccentColor 得设成 #D98A62（÷0.84）。但 AccentColor 同时驱动复选框、焦点环、菜单高亮：白勾在 #D98A62 上只有 2.7:1，焦点环对白 2.6:1，会引入新的 P0。故保留「同色系、比侧栏深一档 + 白字」，把选择权交回：

- 方案 A（当前）：列表深一档，5.19，零连带风险；
- 方案 B：AccentColor 提到 #D98A62，列表与侧栏同色 #AD7758 + 近黑字 4.87，但要连带重做复选框/焦点环颜色；
- 方案 C：侧栏也改成 #956144 + 白字，两处完全一致，但侧栏标志性的「暖底墨字」会变成「暖底白字」。

**4. 命中区取舍**：列表每颗星 18×24，横向低于 24×24（WCAG 2.5.8 AA）基线；这是「更紧」要求的直接结果，只在指针环境成立。若要回到 AA，把 ratingPitch 改回 24、列宽恢复 120 即可。

**5. 证据**（docs/evidence/p0-audit-2026-12-02/）

- p234-selection-states.png（侧栏 / 列表 key / 列表失焦 三联）
- p234-list-selected-active.png、p234-list-selected-inactive.png
- p234-grid-18pt.png

**6. 未完成**：筛选面板的墨色星仍只有代码证据；网格「改前 24pt」的截图被旧构建覆盖，现有 grid18 只能证明现在 18pt，无法并排对比。

**7. 构建**：`xcodebuild -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox'` → BUILD SUCCEEDED。

### 8.5 P0-5 强调色收口落地（2026-12-02）

**1. 改动（4 个文件）**

| 文件 | 位置 | 改前 | 改后 |
| --- | --- | --- | --- |
| UI/DesignTokens/InkPalette.swift | 新增 linkRGB / linkNSColor / link | 无链接令牌 | light #8A5A3C、dark #C88764 |
| Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift | 194-206 | .buttonStyle(.link)（跟随 accent） | plain + 下划线 + InkPalette.link + minHeight 24 |
| Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorRows.swift | 42-56 | Link 默认样式（跟随 accent） | 自定义 label：下划线 + InkPalette.link + minHeight 24 |
| UI/Components/FilterPanelView.swift | 69-77 | bordered + controlSize(.small) | bordered + controlSize(.regular) + tint(InkPalette.link) |

**2. 为什么不用 .buttonStyle(.link) / 默认 Link**：两者都吃 AccentColor。AccentColor 在 P0-2/3/4 已改为侧栏棕 #B77452，13pt 正文对它只有 3.65:1（chrome）/3.45:1（canvas），不达 4.5。深棕 #8A5A3C 对 chrome 5.62、canvas 5.33；深色模式 #C88764 对 #2E2E2D 4.60、对 #242423 5.26。

**3. 实测（浅色，2× 屏截图取色）**

- 「在 Finder 中显示」：渲染为 (131,92,65) #835C41，对 #FBFBFA 5.68:1，带下划线（不靠颜色单独表意）。
- 筛选面板「完成」：文字 (131,92,65)、按钮底 (245,243,241)，5.31:1；regular 控件高 28pt（≥24）。
- 来源网页 Link 用同一令牌，命中区 24pt 高。

**4. 证据**（docs/evidence/p0-audit-2026-12-02/）

- p05-inspector-light.png：查看器 + 详情栏，Finder 链接为深暖棕下划线
- p05-finder-link-zoom.png：链接 2× 放大
- p05-filter-panel-light.png：筛选面板，完成按钮深暖棕、常规尺寸

**5. 开合验证的说明**：筛选面板的工具栏按钮在自动化点击下只产生 hover、随后窗口失焦，无法用点击开合（绝对坐标点击会落到窗口外，cua 的绝对截图坐标未按窗口缩放；相对坐标点击能选中表格行但会让窗口非 key）。本轮临时把 PhotosMainWindowView.swift:33 的 showingFilter 置 true 截图，随后已还原为 false；正式构建的面板默认关闭（p05-final 截图确认）。

**6. 构建**：同 §8.4 命令 → EXIT:0。
### 8.6 P0-6 与 m02304 附赠三项（2026-12-02 晚）

**1. 改动（9 个文件）**

| 文件:行 | 改前 | 改后 |
| --- | --- | --- |
| Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift:169 | .toolbar(id: "imageGallery.mainToolbar.v5") | v6（旧自定义不再匹配，发版后所有人回到默认项集） |
| Features/PhotoViewer/ViewModels/ViewerZoomBridge.swift（新增） | 查看器工具栏只有 − / +，没有滑轨 | ViewerZoomBridge: ObservableObject（scale / applyScale / 环境键 viewerZoomBridge） |
| Features/PhotoViewer/ViewModels/PhotoDetailViewModel+Zoom.swift:81、129 | 无 | setZoomScale(_:)（夹 1...8；≤1.01 回 .fit）、chromeZoomScale |
| Features/PhotoViewer/Views/Detail/PhotoDetailView.swift:81、191-208 | 无 | 生命周期里把 applyScale 挂到 viewModel，onChange(zoomState) 回写 bridge |
| Scenes/MainWindow/PhotosStyle/Toolbar/ViewerToolbar.swift:67、97-104 | 只有 − 图标 + ＋ 图标 | 中间插入 ChromeSlider（1...8，step 0.05，宽 64，AX 名称「缩放比例」/ 值百分比 / id viewerToolbarZoomSlider） |
| Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift:41、56、157；PhotosMainWindowView+Toolbar.swift:110-111 | 无 | @StateObject viewerZoom，注入环境，toolbar 传 scale 与回调 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:76、80 | metadataWidth=min(w,140)，色标与星之间最多 32pt 空档 | ratingPitch=18；metadataWidth=min(w, 18 + 4 + 5*18)=112 |
| UI/Models/PhotoColorLabelPresentation.swift:46、53-58 | 无色标：白底 + 1pt separator 描边（在网格里像复选框） | 新增 borderWidth / showsEmptyFill；无色标且 grid 调用时用描边色实心填充 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:23-31 | dimension 14、border .separatorColor、白底 | border: .secondaryLabelColor, borderWidth: 1.5, showsEmptyFill: false，与未评分圆点同色 |
| UI/Components/Sidebar/SidebarKeyboardNavigation.swift:10、29 | 列可聚焦但 .focusEffectDisabled()，无替代焦点指示 | 新增 sidebarKeyboardFocus 环境值，把聚焦状态下发给行 |
| UI/Components/Sidebar/SidebarRow.swift:23、77-79 | 无焦点指示 | 聚焦且选中时 2pt 描边 SidebarStyle.selectedForeground（近黑 #151413），不吃 hover/点击 |

**2. 焦点环为什么用近黑，不用 link 棕或 primary**

- InkPalette.link #8A5A3C 在侧栏棕底 #AD7758 上只有约 1.1:1，等于没有；
- InkPalette.primary 在深色下是近白 #F0F0EE，压在深色棕 #BF8A6A 上只有约 2.8:1，仍不到 3:1；
- 近黑 #151413 对 light 棕 #B77452 约 4.9:1、对 dark 棕 #BF8A6A 约 5.6:1（截图采样：环 (40,28,18)、底 (194,133,103)）。选它同时满足「与选中文字同色」和「3:1 非文本对比」。

**3. 验证（浅色 / 深色，实拍）**

| 项 | 结果 |
| --- | --- |
| 网格无色标方框 | 浅色实心灰方块 16px（14pt），与未评分圆点同色；深色同样成立 |
| 色标与星间距 | 4pt（旧 32pt 上限）；星距 18pt / 24px；metadata 总宽 112 |
| 侧栏焦点环 | 浅色：近黑环压在棕底上清晰可辨；深色：同样显示，不再依赖系统 focus ring |
| 查看器滑轨 → 画面 | 轨道 x=1274 处单击 → 画面约 5.8×，thumb 到右端 |
| 画面 → 滑轨 | ⌘+ 三次 → 195%，thumb 移到 1...8 的约 14% |

**4. 已知边界**

- 列表视图的色标列仍是白底 + separator 描边：选中行是暖棕底，实心灰块会与底色混在一起，故未跟着网格改；若要统一，应改为「列表列背景随行底色切换」而不是简单换填充。
- 滑轨自身的键盘焦点环是 ChromeSlider 既有的 InkPalette.primary.opacity(0.35)，约 2:1，属 P1 视觉问题（不与本轮 P0-6 冲突），第二轮一并处理。
- 筛选面板的墨色星仍只有代码证据（入口无快捷键、主窗口 AX 树 STALE_SNAPSHOT）。

**5. 证据**（docs/evidence/p0-audit-2026-12-02/）

- p06-grid-light.png / p06-grid-dark.png：网格元数据行 + 侧栏焦点环
- p06-grid-metadata-4x.png：色标方框与星距 4× 放大
- p06-focus-ring-light.png / p06-focus-ring-dark.png：焦点环 4× 放大
- p06-viewer-zoom-195.png、p06-viewer-slider-click.png：滑轨双向验证
- p06-list-light.png：列表视图（未受网格改动影响）

**6. 构建与现场**

xcodebuild -project ImageGallery/ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。临时用于强制网格/侧栏聚焦的两处 onAppear 钩子已删除（grep TEMP-REVIEW = 0）。

副作用：验证过程中把 App 外观切成「浅色」（原「跟随系统」），结束时视图已改回「列表」；系统本身仍是深色。

### 8.7 空色标统一为空心、取消侧栏描边、P0-7 徽标（2026-12-02 晚二）

**起因**：m02707 三条反馈——(1) 网格无色标不该填色，列表同一格也要统一；(2) 取消侧栏选中行的 2pt 描边；(3) 推进 P0-7。

**1. 空色标：网格与列表统一为空心力框**

| 文件:行 | 改动 |
| --- | --- |
| UI/Models/PhotoColorLabelPresentation.swift:48、54 | 只有「有色标」或 `showsEmptyFill: true` 才填充；`false` 时只描边 |
| Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:23-33 | 14pt、1.5pt、`InkPalette.secondaryNSColor`、`showsEmptyFill: false` |
| Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:133-138 | 无色标时描边跟行前景：未选中 secondary、选中且 key 白、选中失焦墨；已上色标仍用 separator |
| 同文件:249-258 | 列表色块从 12pt/1pt 提到 14pt/1.5pt，与网格同尺寸同描边宽度 |

实测（浅色，截图采样）：网格方框边 (102,103,100)、列表方框边 (104,104,104)，同一档灰；选中行方框为白色空心，棕底从方框内透出（内部采样 (157,94,61) 与行底色一致，证明没有填充）。深色同参数，未单独截。

**2. 取消侧栏焦点描边**

- 删除 UI/Components/Sidebar/SidebarRow.swift 的 overlay 与 `sidebarKeyboardFocus` 环境读取；
- 删除 UI/Components/Sidebar/SidebarKeyboardNavigation.swift 的自定义环境键与注入，只保留 `.focusable()` + `.focusEffectDisabled()` + 方向键。
- **代价（明确记录）**：侧栏列可以 Tab 进入、方向键可切换，但进入时没有可见焦点指示（WCAG 2.4.7 不满足）；按下方向键后选中行本身即反馈。这是按 m02707 的明确要求做的取舍，不是遗漏。

**3. P0-7 消息徽标**

| 项 | 改前 | 改后 |
| --- | --- | --- |
| 文字颜色 | `.white`（对 systemRed 3.55:1） | `Surface.inkOnAccent`（固定 #151413，5.19:1） |
| 令牌 | 无 | UI/DesignTokens/Base+Surface.swift:89-91 |
| 背景 | systemRed 不变 | systemRed 不变；红色块对浅色 chrome 3.28:1、对深色 chrome 3.81:1，非文本边界达标 |
| 无数字红点 | 6pt systemRed | 不变（3.28/3.81 ≥ 3） |

验证截图用了临时 `let count = 1`（默认库当前未读为 0），截完已还原为 `unreadReportIDs.count`，grep TEMP-REVIEW = 0。放大图里数字为近黑，红块内不再出现白字。

**4. 证据**（docs/evidence/p0-audit-2026-12-02/）

- p07-grid-light.png：网格空色标（全屏）
- p07-grid-metadata-4x.png：网格方框与未评分点 4× 放大
- p07-list-light.png：列表空色标（全屏）
- p07-list-chip-selected-8x.png：选中行白色空心方框 8× 放大
- p07-badge-ink.png：消息徽标 6× 放大

**5. 构建**：同 §8.4 命令 → EXIT:0；最终构建已移除临时视图/计数钩子并重启。

## 8.8 文档转场、查看器缩放与扩展 P0-8/9/10（2026-12-02 追加）

### 1. 文档转场：从硬切到真实飞行

逐帧抓取（screencapture -x -D 2，约 4 帧/秒，配合 Return 打开）对比出两个独立原因：

1. **列表里的文档行从未登记转场起点。** PhotoListView.swift:411-417 的 publishTransitionSource 只接受 kind == .image，所以 PhotoListTransitionSources 里没有文档条目；beginSharedElementTransition 取不到 source，走 reset 分支，直接一帧切换。同一轮抓取里照片有 7 帧连续飞行、文档 0 帧，与此吻合。
2. **Markdown 纸面在查看器挂载后才开始解析。** MarkdownPaperView.swift:54-61 的 load() 由 .task 触发，落地时先出现空白页 + spinner（/tmp/df3 的 f13-f14），随后才出现正文。

改动：

| 文件:行号 | 改动 |
| --- | --- |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:411-421 | 登记条件改为 kind == .image 或 .document；文档缩略图本来就是页面形状位图，可以承载飞行 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView+SharedTransition.swift:13 | openPhoto 先 prewarmDocument |
| 同上 :54-62 | 新增 prewarmDocument：仅 .md/.markdown，提前触发 MarkdownDocumentStore 解析（结果缓存，查看器直接命中） |
| 同上 :78 | Return、菜单等非双击入口在 beginSharedElementTransition 里也预热 |

验证：transition-doc-flight-early.png 能看到带整页文字的缩略图从列表位置放大；transition-doc-flight-landed.png 落地时正文已经渲染，不再出现空白页。1.2s 的临时慢速抓帧后，PhotoViewerTransitionState.duration 已还原为 0.28（ImageGallery/Features/PhotoViewer/Views/PhotoViewerSharedTransition.swift:153）。

仍需说明的边界：缩略图由 Quick Look 排版，落地页由 app 自己的 MarkdownBlocksView 排版，0.10s 交叉淡化时会有一次行距/字重级别的重排。飞行本身已经连续，不再是"换了一份文档"；若要做到完全无缝，下一步应让文档缩略图也用同一套 MarkdownBlocksView + ImageRenderer 生成，并把 DiskThumbnailCache 从 v2 bump 到 v3。本轮未做。

### 2. 查看器缩放两侧改为 − / +

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/ViewerToolbar.swift:88 | minus.magnifyingglass + opticalScale 1.07 | systemImage "minus" + 默认 opticalScale |
| 同上 :110 | plus.magnifyingglass + opticalScale 1.07 | systemImage "plus" + 默认 opticalScale |

图标名在 IconNames.swift:62-63 保留给菜单/快捷键表使用，未删除。证据：p08-viewer-zoom-minus-plus.png（整窗）、p08-viewer-zoom-crop.png（4× 放大，滑轨两侧已是 − 与 +）。

### 3. 扩展 P0-8 / P0-9 / P0-10

| 项 | 改前 | 改后 | 位置 |
| --- | --- | --- | --- |
| 次级文字 | #7c8387，对 #fbfaf7 3.69:1 | #5f676b，5.53:1 | popup.css:8、17、24、25、41、47 |
| eyebrow | 9px #899194，3.08:1 | 11px #5f676b，5.53:1 | popup.css:14 |
| footnote | 10px #a4aaa7，2.26:1 | 11px #5f676b，5.53:1 | popup.css:47 |
| 禁用按钮文案 | #8d9897 on #d9dfdd，2.20:1 | #575f62 on #d9dfdd，4.83:1 | popup.css:46 |
| 全选/取消全选 | 高约 18px | min-height 24px + padding 2px 4px | popup.css:40 |
| 优先较大图片行 | 高约 24px | min-height 32px + padding 4px 0 | popup.css:41 |
| 复选框 | 系统默认 | 16×16 | popup.css:42 |
| 缩略图可访问名 | 图片 N | 文件名 · 第 N 张 · 已选/未选，随选择刷新 | popup.js:19、24-35、41-42 |

实测（DOM dump）：aria-label 输出为 "photo-1.svg · 第 1 张 · 已选" 等，确有文件名与状态；对比度用 sRGB 相对亮度计算。证据：extension-popup-p0.png。

未做：popup 仍固定 color-scheme: light（暗色系统下扩展保持浅色），这是既有产品选择，归入 P2 再议。

### 4. 构建与现场

构建命令同 §8.4 → EXIT:0；已还原 duration，重启后停在列表视图、浅色外观、47 项默认库。抓帧期间出现过的"允许 Python 查找本地网络设备"是本地测试用 http.server 触发的系统提示，已停掉服务，与应用无关。

### 5. 取消查看器底部计数、全类型角标、工具栏尺寸回退

#### 5.1 取消画布底部计数

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift（viewerCounter） | 图片/文档始终显示「4 / 47」白色胶囊 | 普通图片与文档不再显示；仅保留缩放反馈和 PDF 页码 |
| 同文件（底部 hover sensor） | 整段不可见背景接收 hover 以显隐计数 | 随计数一并删除 |

照片查看器（2026年11月8日 · 5 / 47）底部已无任何计数；缩放时仍出现「195%」反馈，PDF 仍显示页码。截图：p09-viewer-no-bottom-counter.png。PhotoBottomCounterView.swift 文件仍在，但已无引用，可随后清理。

#### 5.2 所有类型都在缩略图右上角显示类型

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoBadgeView.swift（新文件） | 用空格拼出的字符串 + 固定圆角，左右视觉不对称 | 自绘胶囊：按文本尺寸计算宽度，文本按几何中心绘制；水平 6pt、垂直 3pt 内边距 |
| NativePhotoCollectionItem.swift | badgeLabel + badgeContainer | badgeView（NativePhotoBadgeView） |
| NativePhotoCollectionItem+Metadata.swift:6-21 | 仅视频/文档/网页显示角标 | 图片/视频/音频/文档/网页全部显示，文案取 kind.sidebarTitle |
| 同文件 :137-143 | 仅高对比度时描边 | 常态也加 1pt 白色 28% 描边，暗色缩略图上胶囊仍有边界 |
| NativePhotoCollectionItem+Layout.swift | badgeContainer.intrinsicContentSize | badgeView.sizeThatFits()，右上 inset 6pt |

截图：p09-grid-type-badges.png（整窗）、p09-badge-detail-8x.png（8× 放大，胶囊与文字居中）。

取舍：图片类也显示「图片」后，一屏 15 个缩略图会出现 15 个深色胶囊，视觉重量明显上升。本轮按「每一种类型都显示」执行；如果最终觉得图片角标冗余，只需在 updateBadge 里对 .image 返回隐藏，一处改动。

#### 5.3 图标 14pt / 控件 32pt / 滑杆 80pt 回退

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| ImageGallery/UI/Components/ToolbarIconStyle.swift:59-63 | symbol 13 / canvas 15 / cluster 28 | symbol 14 / canvas 16 / cluster 32；新增 zoomSliderWidth 80 |
| NativePhotosToolbar.swift:48 | width 64 | ToolbarIconStyle.zoomSliderWidth |
| ViewerToolbar.swift:101 | width 64 | 同上 |
| ViewerToolbar.swift:88 / 110 | 普通 − / +（上一轮已改） | 保持普通 − / +，不回到放大镜 |

工具栏条本身仍是窗口全宽 1140pt，窗口尺寸未变；但 32pt 命中格让右侧控件簇整体左移约 35pt。若要求控件簇的占用宽度也完全回到改前，需要把相邻控件负 spacing 2pt 或折中到 30pt；本轮未做，等确认。截图：p09-viewer-minus-plus.png、p09-viewer-toolbar-4x.png。

#### 5.4 构建

xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

## 9. P1 首批：查看器边缘箭头与滑杆焦点环

P0 收口后进入 P1。首批只做两条客观、可验证的细节，不改布局与交互模型。

### 9.1 查看器左右箭头在浅色照片上的可见性

| 文件:行号 | 改前 | 改后 |
| --- | --- | --- |
| ImageGallery/Features/PhotoViewer/Views/PhotoNavigationOverlay.swift:161-169 | idle 箭头白 58%、圆盘黑 14%、描边黑 8% | idle 箭头白 96%、圆盘黑 46%、描边黑 18% |
| 同上 :164 | hover 圆盘黑 50% | hover 圆盘黑 64% |
| 同上 :167-168 | 高对比度 idle 64% / hover 78% | 72% / 86% |

计算（sRGB 合成，以纯白照片为最坏情况）：

| 状态 | 圆盘 | 箭头 | 对比度 |
| --- | --- | --- | --- |
| 改前 idle | #DBDBDB | #F0F0F0 | 约 1.2:1 |
| 改后 idle | #8A8A8A | #FAFAFA | 约 3.3:1 |
| 改后 hover | #5C5C5C | #FFFFFF | 约 6.9:1 |

箭头只在照片放大到铺满画布时压在照片上；fit 模式下多数落在深色画布上，原本就足够。因此这次只提升 idle 的下限，不把 hover 做成实心黑。证据：p1-arrow-before.png、p1-arrow-after.png、p1-arrow-compare.png（右缘 300×360 前后并排）。

### 9.2 缩放焦点环：从「单滑杆」改为「整簇」

验收口径按你的要求改过一次：鼠标拖动滑杆时**不出现**强调色外框；用键盘缩放时才出现，并且外框把左侧 −、中间滑杆、右侧 ＋ 一起包住。

| 文件:行号 | 改后 |
| --- | --- |
| ImageGallery/UI/Components/ChromeSlider.swift:23 / 105 | 新增 drawsFocusRing；查看器传 false，把绘制权交给外层整簇 |
| ImageGallery/UI/Components/ChromeSlider.swift:88 / 116-126 | 指针按下即记录 lastPointerInteraction 并隐藏环；焦点变化若发生在 0.35s 内的指针操作之后，不显示环 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/ViewerToolbar.swift:125-135 | 新增整簇 overlay：2pt InkPalette.link、圆角 10、padding −4，包住 32+80+32=144pt 的 −/滑杆/＋ |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Toolbar/ViewerToolbar.swift:144-155 | onChange(of: zoomScale)：0.25s 内的滑杆拖动不触发；其余缩放（⌘+ / ⌘−、−/＋ 按钮）显示环 1.2s 后自动淡出 |

环色沿用 P1 首批取值：InkPalette.link 浅色 #8A5A3C 对 chrome 5.62:1、深色 #C88764 对 dark chrome 4.60:1，均超过 3:1。证据：p1-zoom-cluster-pointer.png（拖动后无环）、p1-zoom-cluster-keyboard.png（⌘+ 后整簇环）、p1-zoom-cluster-faded.png（1.2s 后消失）。

### 9.3 构建与现场

xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

重启后为浅色、网格、47 项；以 image-16 进入查看器，拖动滑杆后按 ⌘+，缩放从上一档升到 750%，标题仍是 9/47。截图与证据均来自该状态。

### 9.4 缩略图类型角标开关

类型角标（图片/视频/音频/文档/网页）改为设置项，默认开，位置在「设置 → 查看 → 显示元素 → 显示类型角标」。

| 文件:行号 | 改动 |
| --- | --- |
| ImageGallery/Core/Constants/UserDefaultsKeys.swift:63 | 新增 showKindBadges |
| ImageGallery/Presentation/ViewModels/Settings/Settings.swift:182-184 / 375-377 | 新增属性与读取，默认 true |
| ImageGallery/Presentation/ViewModels/Settings/Settings+Reset.swift:52 | 恢复查看设置时置 true |
| ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift:105-118 | 在「显示文件名」后新增开关行，accessibilityIdentifier settingsShowKindBadgesToggle |
| ImageGallery/Localizable.xcstrings | 新增 settingsThumbnailShowKindBadgesTitle / Subtitle 三语条目 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:6-22 | 关闭时直接 hidden；文件缺失的 ⚠ 不受开关影响 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView+Grid.swift:23 | 把 settings.showKindBadges 传入网格 |

关闭只影响「类型」角标，不隐藏加载失败等健康告警。实测关闭后整屏 15 个缩略图右上角全部为空，重新打开后恢复。证据：p1-settings-type-badges.png、p1-type-badges-on.png、p1-type-badges-off.png。

## 10. P1 第二批：字阶与筛选面板动作层级（2026-12-02）

这一批只做两件事：把「说明」和「分组标题」从 10–11pt 的辅助层里再分出 12pt 一档，让它们不再和 10pt 元数据挤在同一层；让筛选面板的「清除」和「完成」不再互相抢注意力。颜色、间距体系、控件尺寸均未改。

### 10.1 P1-1 全局字阶

实测 macOS 语义字号：body 13、callout 12、subheadline 11、footnote 10、caption 10。改前设置说明用 caption（10），筛选/详情分组标题用 subheadline semibold（11），两者与 13pt 行标题只差 2–3pt，P0 阶段把灰字压深后层级更弱。

| 文件:行号 | 改动 | 结果 |
| --- | --- | --- |
| ImageGallery/UI/DesignTokens/Typography.swift:41 | 新增 panelSectionTitle = Font.callout.weight(.semibold) | 分组标题 11 → 12，semibold 不变 |
| ImageGallery/UI/DesignTokens/Typography.swift:46 / 100 | 新增 supportingText = Font.callout；settingsRowDescription 指向它 | 设置说明 10 → 12 |
| ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:187-190 | 说明文字 .lineSpacing(2) | 两行说明不再挤在一起 |
| ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:248-251 | 分组脚注同样 .lineSpacing(2) | 脚注与行说明同节奏 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Sidebar/PhotosSidebar+SectionHeader.swift:106 | 分组标题 .tracking(0.25) | 小字号全大写式分组更易扫读，不增加字重 |
| ImageGallery/Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorSupport.swift:61 | sectionTitle 改用 panelSectionTitle | 详情栏四个分组 11 → 12 |
| ImageGallery/UI/Components/FilterPanelView.swift:85-88 / 246-247 | activeFiltersTitle 与 sectionHeader 改用 panelSectionTitle | 筛选面板分组 11 → 12 |

设置页前后对比：p1-settings-typography-before.png（说明 10pt）与 p1-settings-typography-after.png（说明 12pt + 行距 2）。拼图 p1-settings-typography-compare.png 只截说明文字区域，避开两次启动之间开关状态的差异。主界面最终稿 p1-main-typography-final.png；详情栏分组标题 p1-inspector-section-title.png。

两张均在深色下截取，字号变化与明暗无关；开关差异不是本次改动。

### 10.2 P1-3 筛选面板动作层级

改前「全部清除」和「完成」都是 bordered + 28pt 高，右侧出现两个同等重量的按钮。清除是破坏性但可逆的次要动作，完成是关闭面板的主动作，二者不应同级。

| 文件:行号 | 改动 | 结果 |
| --- | --- | --- |
| ImageGallery/UI/Components/FilterPanelView.swift:64-78 | 清除改为 plain 文字按钮；supportingText medium、textSecondary、水平 padding xxs、minHeight 24、contentShape(Rectangle()) | 视觉退到第三层，点击区仍 ≥24pt；完成保留唯一 bordered |
| ImageGallery/UI/Components/FilterPanelView.swift:82-84 | 当前筛选标题改用 panelSectionTitle | 与下方标签/形状/最低评分同阶 |
| ImageGallery/UI/Components/FilterPanelView.swift:246-247 | sectionHeader 改用 panelSectionTitle | 三个分组标题 12 semibold |

前后对比：p1-filter-hierarchy-before.png、p1-filter-hierarchy-after.png、p1-filter-hierarchy-compare.png。截图里筛选「横向」处于激活态，因此能同时看到清除、当前筛选 chip 和完成。

清除按钮没有改成红色：它不删除数据，只是撤销筛选条件；红色会把它误读成危险操作。保持 secondary 文字 + 完整 24pt 命中区，是这一层级的正确重量。

### 10.3 验证与现场

最终构建：xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

最终运行态：深色、网格、47 项、类型角标开；查看器停在 2026年11月8日 · 7/47，详情栏打开。P1-1 / P1-3 的临时筛选注入已删除，grep TEMP-REVIEW 为 0。

未做：P1-2 卡片信息密度、P1-4 设置页留白、P1-5 工具栏右侧簇节奏、P1-6 记忆点；这些需要先定方向，等拍板后再动。

## 11. P1-2 卡片信息密度：图片类型角标默认隐藏

### 11.1 问题

原实现给每一种素材都挂右上角类型胶囊：图片、视频、音频、文档、网页。当前一屏 15 个缩略图里，10 张图片全部重复「图片」，真正携带信息的只有 4 个「文档」和 1 个「视频」。胶囊是 68% 黑底 + 白色 11pt semibold + 白色 28% 描边，视觉重量高于文件名，读者先看到一排相同的标签，再看到照片。

这里的问题不是角标做错了，而是把「图片」当成需要标注的类型。缩略图本身已经说明了图片；重复 42 次只增加噪音，不增加信息。

### 11.2 方案

新增一个从属开关，而不是删掉图片角标：

- 父开关「显示类型角标」保持原语义，控制全部角标的开关。
- 子开关「图片也显示类型角标」默认关闭。关闭时，图片不标；视频、音频、文档、网页仍标。
- 子开关只在父开关打开时显示，避免在总开关关闭时出现一个无效的子项。
- 角标样式、位置、尺寸完全不变：不改 68% 黑底、11pt semibold、6pt 内边距、右上 6pt inset。这一档只改「什么时候出现」，不改「长什么样」。
- 默认值对老用户同样生效；没有数据迁移，没有改写已有库。

### 11.3 改动

| 文件:行号 | 改动 |
| --- | --- |
| ImageGallery/Core/Constants/UserDefaultsKeys.swift:64 | 新增 showImageKindBadges |
| ImageGallery/Presentation/ViewModels/Settings/Settings.swift:188-190 | showImageKindBadges 默认 false；写入 UserDefaults |
| ImageGallery/Presentation/ViewModels/Settings/Settings.swift:384-386 | 启动时读取；键不存在时保持 false |
| ImageGallery/Presentation/ViewModels/Settings/Settings+Reset.swift:53 | 恢复查看偏好时置 false |
| ImageGallery/Scenes/Settings/Views/SettingsView+Thumbnail.swift:108-133 | 父开关加条件分隔线；新增子开关，仅父开关开启时显示；identifier settingsShowImageKindBadgesToggle |
| ImageGallery/UI/Copy/Copy+SettingsPage.swift:42-44 | 父说明去掉「图片」；新增子开关标题/说明 |
| ImageGallery/Localizable.xcstrings | 新增 settingsThumbnailShowImageKindBadgesTitle / Subtitle 三语；父说明同步改为只列视频/音频/文档/网页 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:16 | 条件改为 configuration.showImageKindBadges || kind != .image；图片默认隐藏 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:11 | Configuration 增加 showImageKindBadges |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItemSupport.swift:24,42 | RenderedState 增加该字段，参与 cell 刷新判断 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotosCollectionGrid.swift:16,257,284,383 | 从 SwiftUI 到 AppKit item configuration 透传 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoGridPresentation.swift:13,30,47 | presentation 增加默认 false 的字段 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainContent/PhotosMainContentView+Grid.swift:24 | 传入 model.settings.showImageKindBadges |

### 11.4 验证

构建：xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

默认状态（父开、子关）：47 项、网格、深色。首屏 15 个缩略图里只剩 4 个「文档」和 1 个「视频」，共 5 个胶囊；42 张图片不再出现「图片」。其余角标的位置、尺寸、颜色与改前完全一致。

打开子开关后，图片角标立即恢复，首屏重新出现 15 个胶囊；再关闭立即消失。说明子开关是实时生效，而不是只在下次启动生效。

设置页：父开关「显示类型角标」打开时，子行「图片也显示类型角标」出现在其下方；父开关关闭时子行隐藏。子开关默认关闭，可独立持久化。

证据：

- docs/evidence/p0-audit-2026-12-02/p12-badge-before-all.png：全部类型都挂角标，首屏 15 个。
- docs/evidence/p0-audit-2026-12-02/p12-badge-after-default.png：默认只标非图片，首屏 5 个。
- docs/evidence/p0-audit-2026-12-02/p12-badge-compare.png：同一区域并排对比。
- docs/evidence/p0-audit-2026-12-02/p12-settings-image-badge.png：设置页的子开关与说明。

### 11.5 取舍与副作用

- 图片类型不再静态可见。需要「每一张都标」的用户，打开子开关即可恢复；默认选择的是安静。
- 列表视图的「文件类型」列不受影响；这一档只改网格角标。列表仍然逐行显示 MD/PDF/JPG/MP4 等扩展名。
- 角标样式没有降透明度、没有缩字号。非图片类型的数量少，保留原有对比度是合理的；如果为了少几个胶囊把「文档」也做淡，会削弱它真正的提示价值。
- 没有改「显示文件名」默认值。文件名与角标是两类信息，不能因为角标多了就连带关掉文件名。

### 11.6 现场

最终运行态：深色、网格、47 项；父开关开、子开关关；首屏 5 个角标。临时审查钩子为 0（grep TEMP-REVIEW 无结果），工作树未提交。

## 12. P1-4 设置页留白与层级

### 12.1 问题

设置窗口固定 820×600。改前页面标题「通用 / 图库 / 查看 / 浏览器」用 Typography.formTitle（title2 semibold，22pt），每个分组标题也用 Typography.title（同样 22pt semibold）。一页里出现四到五个同尺寸大标题，页面标题不再独占一级；分组之间的 32pt 留白又被这些标题切碎，读者先看到一排大标题，才看到真正要改的行。

行内还有两个具体问题：

- 默认导入文件夹的值「未设置」放在一个会撑满剩余宽度的 Text 里，浮在行中间，和右侧「选择…」按钮不在同一列；说明文字因此被挤成两行。
- 行标题 13pt medium、说明 12pt secondary、分组标题 22pt semibold，层级跨度太大，缺少 13pt 这一档的组标签。

### 12.2 方案

- 页面标题保持 22pt semibold，独占一级。
- 分组标题降到 13pt semibold，使用 primary ink；不加全大写、不加字距。它是组标签，不是第二个页面标题。
- 页面内边距 32 → 28，组间距 32 → 24，行间距 16 → 12；行最小高 40 不动，控件命中区不变。
- 默认导入文件夹的值改为 200pt 右对齐列，短值「未设置」贴住「选择…」，长路径在该列内中间省略。
- 不加 contentMaxWidth。窗口固定 820pt，侧栏 215pt，内容区约 549pt，已经在 520–560 的合理阅读宽度内；再加一层 maxWidth 只会让右侧控件列提前换行。

### 12.3 改动

| 文件:行号 | 改动 | 结果 |
| --- | --- | --- |
| ImageGallery/Scenes/Settings/Views/SettingsView+Components+SettingRow.swift:139-146 | 分组标题从 Typography.title + textPrimary 改为 Typography.body.weight(.semibold) + textPrimary | 22pt 组标题退到 13pt，页面标题独占一级 |
| ImageGallery/Scenes/Settings/Views/SettingsView+Body.swift:164-166 | contentInset 32→28；sectionSpacing 32→24；rowSpacing 16→12 | 页面更紧凑，组与组之间仍有明确停顿 |
| ImageGallery/Scenes/Settings/Views/SettingsView+Library.swift:53-61 | 导入文件夹值从 maxWidth infinity 改为 maxWidth 200、trailing 对齐 | 「未设置」贴住「选择…」，说明不再被中间值挤断 |

### 12.4 验证

构建：xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

深色、820×600、1484×1086 截图：

- p14-settings-before-view.png / p14-settings-after-view.png：改前「查看」有四个 22pt 标题；改后页面标题 22pt，分组 13pt semibold。
- p14-settings-compare-view.png：改前/改后并排。
- p14-settings-after-general.png：通用页，三个分组读作组标签，不再和「通用」抢。
- p14-settings-after-browser.png：Safari / Chrome 两个分组退到组标签，页面标题「浏览器」重新成为唯一大标题。
- p14-settings-after-library.png：导入文件夹值已贴住按钮，说明换行自然；数据文件夹路径仍以紧凑形式显示。
- p14-settings-before-view-lower.png：改前「查看」下半屏，保留作对照。

肉眼结果：页面标题与分组标题拉开了约一个字号层级；组间距从 32 降到 24 后，页面从「四个大标题 + 松散行」变成「一个页面标题 + 若干安静分组」。分组标题用 primary ink 而不是 secondary，是为了避免和 12pt 说明文字混成同一层灰色；代价是它比行标题只重不大小，依赖组间距和分隔线区分。

### 12.5 取舍

- 分组标题没有继续用 secondary。secondary 版本在「查看」页读起来像 caption，尤其「缩略图布局」「高级」两个短标题；primary 版本更明确，且仍比 22pt 页面标题轻得多。
- 没有把分组标题加到 14pt。13pt 与行标题同字号，靠 semibold 和组间距区分；14pt 会让「组标题」和「行标题」的差距变得像两级标题，反而更吵。
- 没有改控件列宽度。820pt 窗口下控件列已经右对齐，真正错位的是「未设置」这一个值；只修值列，不动全局。
- 数据文件夹路径仍显示为 Library/Application Support，而不是完整绝对路径；完整路径在 hover 的 help 里，点击「在 Finder 中显示」才是定位动作。本轮没有改这个信息架构。

### 12.6 现场

最终运行态：深色、设置窗口 820×600、浏览器页；应用 PID 8442，设置窗口 id 1297。临时审查钩子为 0，工作树未提交。

## 13. P1-6 悬停记忆点：缩略图上浮与文件名浮现

### 13.1 问题与方向

网格默认关闭文件名（ImageGallery/Presentation/ViewModels/Settings/Settings.swift:177 的 showFilename 默认 false）。静止卡片只有照片、评分点和色标；鼠标移入时原来只有 1pt 细边框，在 47 项网格里很难一眼确认“我现在指着哪一张”。放大缩略图会改变网格几何和滚动位置，不适合浏览；常驻文件名又会让网格变吵。

选择方向 ①：hover 时缩略图上浮 2pt，并在缩略图底部浮出文件名。它不改变网格密度、不新增常驻 UI，符合相册“把照片拿起来”的内容优先气质，也补上文件名默认隐藏后的可发现性。没有选择方向 ②（侧栏分组细线 + 选中行 3px 棕条）：当前选中行已经是整行暖棕底，再加左条会重复；且需要重做选中态，改动大、收益小。

### 13.2 行为

- hover 未选中的卡片：缩略图 canvas 上移 2pt，文件名从底部淡入；指针移出时反向。
- 文件名只在“显示文件名”关闭时浮出；常驻文件名开着时不重复显示。
- 选中态不位移：避免选中的卡片在指针下跳动；文件名仍按 hover 显示。
- reduce motion 下不做位移动画和淡入，直接切换终态。
- 文件名 11pt medium 白字，单行、中间截断；底部叠一层透明到 62% 黑的渐变，不铺整块实色条。
- 该 caption 不作为独立 AX 元素；文件名本来就在 cell 的 accessibility label/value 里，避免 VoiceOver 重复读。

### 13.3 改动

| 文件:行号 | 改动 |
| --- | --- |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItemSupport.swift:254-275 | 新增 NativePhotoHoverCaptionView（isFlipped、hitTest nil）与 NativePhotoHoverScrimView（CAGradientLayer，透明→黑 0.62，locations [0.35,1]） |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:28-30、131-149 | 新增 hoverCaptionContainer / hoverScrimView / hoverCaptionLabel；容器放在 thumbnailView 与 focusRingView 之间，初始隐藏；label 11pt 白字、中间截断、关闭 AX |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:196-206 | prepareForReuse 清 hover 动画、复位 transform/alpha/hidden、清空文件名 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:247 | apply 时写入 photo.filename，并在选中态更新后同步 hover 呈现 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:109-123 | 容器贴 imageFrame、按缩略图圆角裁切；caption 左右 10pt、高 16pt、距底 10pt；宽小于 32pt 时隐藏 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:159-224 | updateHoverPresentation / updateHoverLift / updateHoverCaption；上浮 2pt；caption 显示条件 isHovered && !showFilename；0.12s ease-out；reduce motion 时 duration 0 |
| ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Thumbnail.swift:95-99 | setHovered 先刷新选中态，再统一更新 hover 呈现 |

### 13.4 验证

构建：xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

主窗口 1140×812、浅色、47 项，验证时临时关闭“显示文件名”：

- p16-hover-before.png / p16-hover-grid.png：image-6 静止 vs hover；hover 后缩略图上移 2pt，底部浮出 image-6.jpg，仍有原来的 hover 细边框。
- p16-hover-before-after.png：同一区域 2× 并排；左图文件名关闭且静止，右图 caption 与上浮同时出现。
- p16-hover-longname.png：长文档名在 caption 内中间截断为“技术升....V1.0.md”，没有撑破缩略图，也没有盖住底部评分。
- p16-hover-selected.png：hover 状态下点选后，缩略图不再额外上浮；选中外观仍由原来的白色对比环表达，caption 保留到指针移出。

限制：用合成指针一次跨格时，AppKit 的 tracking 有时收不到旧格 mouseExited，截图会看到上一格 caption 残留；改成连续小步移动后旧 caption 正常清除。这是合成指针的路径不连续，不是真实鼠标事件。reduce motion 只验证了代码分支（duration 0、直接切换终态），没有切换系统“减弱动态效果”做运行时截图。

### 13.5 取舍

- 上浮只做 2pt。3pt 会更明显，但会让整行网格在指针移动时产生更大的“呼吸”；2pt 在 2× 截图里约 4px，足够被看见，又不破坏网格基线。
- 没有把网格文件名默认值改成 true。hover caption 是为“文件名关闭”准备的补充，不应该反过来强迫常驻文件名；默认值仍是 false。
- 只做网格。列表视图本来就有文件名列，再加 hover caption 是重复信息。
- caption 不做独立 AX 元素。文件名已经在 cell 的 accessibility value 里；再暴露一个重复的静态文本会让 VoiceOver 在同一格读两遍。

### 13.6 现场

验证完成后已把“显示文件名”恢复为开；当前应用是浅色、网格、47 项，文件名常驻，hover caption 不显示（符合条件逻辑）。工作树未提交，临时审查钩子为 0。


## 14. P1-7 文档缩略图同源：Markdown 纸页与缩略图共用一套排版

### 14.1 问题

原文反馈（m02831）：文档查看的共享元素转场「并不是缩略图平滑放大的感觉，而是转场放大时缩略图的文档被替换」。根因不在转场曲线：网格/列表的文档缩略图来自 Quick Look 的文本方页，查看器里的 Markdown 则是 app 自己用 MarkdownBlocksView 排版的纸页。两者字形、行宽、页边距不同，转场落地时必然读作「换了一份文档」。

### 14.2 做法

| 文件:行号 | 改动 |
| --- | --- |
| ImageGallery/Features/PhotoViewer/Views/Detail/Markdown/MarkdownPageThumbnailRenderer.swift:14-75 | 新增 MarkdownPaperLayout（pageWidth 512、pageHeight 按 portraitAspect、insets 48/52/48/52）与 MarkdownPageThumbnailRenderer；用 MarkdownBlocksView 渲染同一纸页，ImageRenderer 2–4× 后交给 DocumentPageThumbnailComposer |
| ImageGallery/Core/Cache/DocumentThumbnailGenerator.swift:82-92 | Markdown 在 Quick Look 之前先走 MarkdownPageThumbnailRenderer，成功则直接缓存并返回；失败才回退 QL |
| ImageGallery/Core/Cache/DocumentThumbnailGenerator.swift:135-168 | 抽出 cache(_:for:tier:cost:)；QL 与 Markdown 结果统一写入 ThumbnailCache + DiskThumbnailCache，cost 缺省按像素×4 估算 |
| ImageGallery/Core/Document/MarkdownDocumentStore.swift:21-26 | 新增 cachedDocument(for:)，同步读取已解析文档 |
| ImageGallery/Features/PhotoViewer/Views/Detail/Markdown/MarkdownPaperView.swift:15-24、37-42、61-77 | 新增 initialDocument；首帧用 document ?? initialDocument；load() 先取 cachedDocument，未命中才异步解析 |
| ImageGallery/Features/PhotoViewer/Views/Detail/PhotoDetailView+Canvas.swift:49-54 | 创建 MarkdownPaperView 时传入 MarkdownDocumentStore.shared.cachedDocument(for:) |
| ImageGallery/Features/PhotoViewer/Views/Detail/Markdown/MarkdownBlockView.swift:29-57 | MarkdownBlocksView 新增 usesLazyStack（默认 false）；查看器传 true，缩略图保持 eager VStack，避免 ImageRenderer 只画视口 |
| ImageGallery/Core/Cache/DiskThumbnailCache.swift:10-18、68 | 缓存目录 v2→v3；v2 的 Quick Look 方页不再命中，首次滚动会重新生成同源页 |

### 14.3 验证

构建：xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-review-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' -quiet build → EXIT:0。

缓存：~/Library/Caches/ImageGallery/Thumbnails/v3/256 有 52 个文件；其中两张文档缩略图已是 app 排版的纸页，尺寸分别约 106×210、130×172，不是 Quick Look 的统一方页。说明 MarkdownPageThumbnailRenderer 成功，不是回退路径。

逐帧：/tmp/lzm 的 14 帧序列（窗口截图）里，f05 仍是约 40×56 的缩略图，f06 出现小页面，f07 中等页面，f08 接近满页，f09/f10 满页并淡出 overlay，f11 稳定。页面内容与列表缩略图同源，不再出现「缩略图 → 另一份文档」的替换。

主线程：sample 11008 2 后，主线程共 1519 样本，NSHostingView.layout 只有约 16 个样本；此前同类样本 296/296 都在 layout，MarkdownInlineText/文本布局不再主导。usesLazyStack 把查看器的首屏布局成本压下来了。

证据：

- p17-document-thumbnails-list.png：列表视图，四份文档的缩略图均为 app 排版的纸页。
- p17-document-thumbnails-viewer.png：同一 Markdown 在查看器中的完整纸页。
- p17-document-thumbnail-compare.png：左侧列表缩略图 7×，右侧同一文件查看器页；标题、文档编号灰条、正文层级一致。
- p17-document-transition-scale.png：转场中段的较小页面，说明页面是在从缩略图放大，而不是先空着再硬切。

限制：窗口截图调用本身耗时约 0.2–0.6 秒，系统负载还会让某一帧的采集被推迟，因此截帧时间只能证明顺序（缩略图 → 小页 → 中页 → 满页），不能当作精确动画时长。可以确认的是不再出现「缩略图静止一帧后整页硬切」的单帧跳变；首屏仍有约 1 秒量级的过渡，这与 0.28 秒飞行、目标位布局发布和窗口截图本身的开销叠加有关，后续可用 signpost 再精测。

### 14.4 取舍

- 缩略图在固定 512pt 页宽排版，再缩到 tier 像素；查看器纸页按窗口可用宽度重新 fit。两者共用 MarkdownBlocksView、排版 token 和页边距，但不是像素级同一张图——行宽会随查看器纸页宽度略有差异。这是「同源」而不是「同一张连续位图」。
- 缩略图渲染器保持 eager VStack。ImageRenderer 只绘制布局后的页面；如果这里也用 LazyVStack，离屏渲染只会得到视口内的几块，纸页会是空的。
- cachedDocument 只在缩略图生成已经解析过这个文件时命中。若单元格直接命中 v3 磁盘缓存、本次会话从未解析过该文件，查看器仍会走异步解析；这条路径不会回退到 Quick Look，但可能先看到一帧 ProgressView。后续可在读取磁盘缩略图时顺带预热文档解析，本轮没有做。
- bump v3 会让旧的 Quick Look 文档缩略图全部失效，首次进入图库会重新生成文档缩略图；这是为了让旧 Quick Look 方页不继续压过同源页。

### 14.5 现场

最终运行态：浅色、列表、47 项；查看器第 4/47 项 Markdown，纸页完整。临时日志已移除，工作树待提交。
