# ImageGallery · 主窗口与浏览器扩展 · 打磨优化方案

- 日期：2026-12-03
- 范围：主窗口网格 / 列表 / 筛选抽屉 / 空状态 / 工具栏 + Chrome 扩展 popup。设置页已单独审过，不在本轮。
- 方式：真实运行截图逐张描述 → 源码定位到行 → ui-ux-pro-max + modern-web-guidance 检索 → 按 P0/P1/P2 出方案。
- 状态：**审查结论 + P1/P2 实施记录。** 2026-12-03 已按 P1-A → P1-B → P1-C → P2 完成施工；每档均停下构建并实拍确认。实施期间补记 1 条 popup 深色对比度问题（P0 补记，已修）。

---

## 0. 先给结论

- **P0 本轮新增 0 条。** 上一轮 P0 已收口；18×24 的评分横向节奏是按你要求的密度取舍，旧报告 §8.4 已明确记录，只在指针环境成立。侧栏焦点环是按你的要求移除的已知取舍。两项都不在本轮重开。
- **P1 6 条，P2 3 条，均已实施并构建通过。**
- **P0 补记 1 条（已修）**：popup 深色主按钮白字 on `#C88764` 实测 2.96:1，低于 4.5；改为近黑字 `#1C1C1B` 后 5.77:1。这是 P2-3 深色模式落地后才暴露的问题。
- 一句话：**现在像「暖纸皮肤的文件夹管理器」——照片是内容，但每张卡下面挂着一排占位符，右侧筛选还会把工作区挤窄；应该像「一张暖纸上的相册工作台」——照片独占视觉重音，元数据在需要时出现，筛选浮在内容之上而不是把内容推走。**

三件容易误判的事，先排除：

1. 空状态的「查看全部」在截图里是灰底黑字，不是按钮样式错了；那是窗口失焦（交通灯也变灰）。它的实际样式是 `.borderedProminent` + `controlSize(.regular)`（`EmptyStateView+Body.swift:143-157`）。
2. 工具栏**不是没分组**。import/export/delete/bell 共用一个 `library.primaryActions` slot，浏览控件和缩放各占一个 slot（`PhotosMainWindowView+Toolbar.swift:144-168`、`NativePhotosToolbar.swift:21-64`）。只在 P2 讨论「组内节奏」。
3. 列表的 inset 白底圆角行是原生 `Table` 的呈现（`PhotoListView.swift:155-160`），不是自绘错误。

---

## 1. 我实际看到的

### 1.1 主窗口（1140×812，浅色）

| 画面 | 我看到的 |
|---|---|
| 网格 / 全部素材 | 左栏 220pt 左右，暖白纸底；47 项，5 列。每张卡图下固定一排「一个空心小方框 + 五个灰点」；未评分是 5 个 7pt 实心点，已评分是 3 颗实心星 + 2 个灰点。文件名 12–13pt 灰字，长文档名被中间截断。 |
| 列表 / 全部素材 | 原生 inset 表：名称 / 大小 / 日期 / 评分 / 色标 / 文件类型。未评分同样是 5 个点；色标列每行一个空心方框；文件类型列重复名称尾部的 MD/PDF/JPG。选中行是浅灰底黑字（窗口失焦态），不是棕色。 |
| 文档筛选 | 4 个文档缩略图排一行，标题「文档 共 4 项」，下方整片空白；没有「清除筛选」入口，也没有结果范围提示。 |
| 筛选抽屉打开 | 右侧固定 320pt 抽屉（`PhotoInfoInspectorMetrics.idealWidth`），与主内容**并排**，不是覆盖。网格从 5 列被压到 3 列；文件名只剩「后期页...V1.0.md」「技术升...V1.0.md」这种 4–5 个汉字。抽屉内是「筛选 / 完成」、标签 1111/222、形状三分项、最低评分五星；内容不多，但占满全高。 |
| 空状态 / 音频 0 | 居中灰色线性图标 + 标题「当前筛选下没有匹配的项目」+ 说明「调整侧边栏筛选，或回到「全部」查看所有照片」+「查看全部」按钮。实际只是侧栏选中了「音频」，没有结构化筛选。 |
| 查看器 / 文档 | 顶栏返回箭头、中央约 680pt 纸页、右侧深灰圆形下一张按钮，无侧栏；纸页与画布都是暖白，靠阴影分层。 |

### 1.2 Chrome 扩展 popup（380×620）

- 顶部 eyebrow「IMAGEGALLERY / COLLECT」、20px 标题、灰色 subtitle、右上 34×34 刷新按钮。
- 图片预览 3 列方形缩略图，选中态是 2px 蓝描边 + 右上 20px 蓝色✓圆牌。
- 底部**两个同款深蓝通栏按钮**上下堆叠：「保存当前网页」「保存到 ImageGallery」，中间夹「全选 / 优先较大图片」。
- 整屏是冷蓝 `#385d80` / `#324e63` + 暖白 `#fbfaf7`，与应用主体的暖棕 `InkPalette` 是两套品牌色。

### 1.3 深色历史截图

- 网格选中为棕色底/白描边，列表选中为棕色整行；暗色照片（image-6/image-16）边缘融入 `#242423` 画布，只能靠极淡分隔线分辨。
- 工具栏仍是一长排图标；类型角标默认只标视频/音频/文档/网页，图片不标（上一轮 P1-2 已做）。

---

## 2. 定基调

### 2.1 它现在像什么

**一只暖纸皮肤的文件夹管理器。**

暖纸底（`#FBFBFA` / `#F5F5F3`）和暖棕选中（`#AD7758`）这一层是对的，确实在往「有温度的相册纸」走。但一进入内容区，照片的主体性被两件事削弱：

1. **每张卡都带一排占位符。** 未评分时 5 个点 + 1 个空心方框，像「••••• □」的骨架；47 项就是 282 个重复符号。照片不是唯一的视觉重音。
2. **筛选是「推走内容」而不是「浮在内容上」。** 320pt 抽屉与主内容并排，1140pt 窗口下主内容只剩约 600pt，网格掉到 3 列，长文件名失去辨识度。

扩展 popup 则像**另一个产品的工具页**：冷蓝、两个同权重主按钮、和主应用没有视觉血缘。

### 2.2 它应该像什么

**一张暖纸上的相册工作台。**

| 维度 | 现在 | 应该 |
|---|---|---|
| 视觉重心 | 照片 + 每卡固定元数据占位，两套重音 | **照片是唯一重音**；评分/色标有值才常驻，无值在 hover/focus 出现 |
| 筛选 | 固定 320pt 并排，挤压网格 | 宽窗常驻 300–320；窄窗改成覆盖式抽屉/popover，不改变网格列数 |
| 空状态 | 所有 scoped empty 都说「筛选下没有匹配」 | 音频说音频、视频说视频；只有真的开了筛选才说筛选 |
| 长文件名 | 中间截断，无全文入口 | 截断 + tooltip / 悬停全文 / 选中后状态栏，三选一 |
| 扩展品牌 | 冷蓝 + 暖白，两个主按钮 | 暖棕 + 暖白，一个主按钮；和主应用同一套强调色 |
| 动作层级 | 扩展两个通栏深蓝按钮抢注意力 | 每屏一个主 CTA，另一个降为描边/文字 |

一句话对比：**现在是「系统控件外面套了一张暖色纸，纸上再排满元数据」；应该是「一张暖色纸，照片在上面，控件退到边缘」。**

### 2.3 品类参考（不是硬套）

ui-ux-pro-max 的 product 库搜 `macOS photo library manager professional`、`photo management` 都是 **0 条**，所以我不拿它当「相册品类」依据。style 库搜 `warm paper editorial library` 命中 **e-ink-paper**：

- Paper-like / matte / high contrast / reading / calm / slow tech；
- 色板 Off-White `#FDFBF7`、Paper White `#F5F5F5`、Ink Black `#1A1A1A`；
- 效果是 grain/noise、sharp transitions、no motion blur；
- 适合阅读、数字报纸、极简日志；它自己标注 dark mode **not-recommended**。

我只借它的**纸感、克制、清晰层级**，不照搬「深色不建议」——本项目有深色模式，深色应保留暖灰而不是纯黑。这个参考也解释了为什么当前「每卡一排点阵」显得吵：e-ink 的安静来自留白，不是来自重复符号。

---

## 3. P1：明显拉低质感的问题

### P1-1 筛选抽屉固定 320pt 并排，挤压主网格

**位置**

- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView.swift:180-192`
- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/PhotosMainWindowView+Presentation.swift:10-34`
- 对照策略：`PhotosMainWindowView+Presentation.swift:147-167`（`LibraryInspectorPresentationPolicy`）

**现状**

`workspaceContent` 是 `HStack { mainSplitView; filterInspectorDrawer }`；抽屉连续两次 `.frame(width: PhotoInfoInspectorMetrics.idealWidth)`，固定 320，没有 min/ideal/max，也没有宽度断点。1140pt 窗口、220pt 侧栏、320pt 抽屉之后，主内容约 600pt；截图里网格只剩 3 列，长文档名被截到 4–5 个汉字。

**为什么是问题**

筛选是次级任务，不应该改变主工作面的几何。现在打开筛选，用户丢失的是「照片的排列」和「文件名的可读性」，而不只是多了一个面板。它和批量详情抽屉的响应式策略也不一致：后者至少有 300/320/440 和 820pt 折叠阈值（虽然外层又套了固定宽度，见 §6 附注）。

**建议做法**

- 宽窗（主内容 ≥ 820–900pt）：常驻右侧栏，宽度 300–320，保留现在的视觉处理。
- 窄窗（主内容 < 820–900pt）：不要并排。改成 trailing overlay / popover，下面加一层轻 scrim；抽屉宽度 300–320，覆盖在网格上，不改变列数。
- 复用/扩展现有的 `LibraryInspectorPresentationPolicy` 滞回逻辑，不要为筛选再写一套阈值。
- 抽屉打开时把焦点移入第一个可操作控件；Esc 关闭；关闭后焦点回到工具栏筛选按钮。当前 `FilterPanelView` 只有「完成」按钮关闭，没有 Esc（`FilterPanelView.swift:81`）。
- 不要用固定 320 的 `HStack` 作为唯一形态。

**依据**

- modern-web-guidance `responsive-design`：按**容器宽度**适配，不按 viewport；窄宽度应改变呈现，而不是把内容压到不可读。
- modern-web-guidance `navigation-drawer`：同一元素宽屏可常驻、窄屏应变为抽屉；抽屉要能 Esc/遮罩关闭并把焦点还给触发者。
- modern-web-guidance `dialog`：模态层要有焦点移入、Esc、关闭后焦点返回。
- ui-ux-pro-max quick-reference：`drawer-usage` 抽屉用于次级导航；`data-density` 限制单屏信息密度。
- frontend-design：空间构图要让主内容拥有最大面积，chrome 退到边缘。

**预计改动量**：M（1 个 workspace 布局 + 1 个策略 + 焦点/ Esc + 3 档宽度截图）。

**验收**

- 1140×812 打开筛选：网格仍为 5 列，或至少长文件名能读到 8 个以上汉字；不再从 5 列掉到 3 列。
- 900 / 820 宽：抽屉变为覆盖式，网格列数不变；Esc 可关；焦点回到筛选按钮。
- 1400×860：常驻侧栏仍正常，不出现双抽屉。

---

### P1-2 空状态把「范围为空」错误归因成「筛选无匹配」

**位置**

- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/LibraryEmptyStatePresentation.swift:102-103`
- `:114-121` `scopedNoResults()`
- 调用方：`PhotosMainContentView+EmptyState.swift:13-31`

**现状**

`.smartFolder, .media` **无条件** `return scopedNoResults()`；`scopedNoResults()` 固定返回 `Copy.emptyNoMatchFilter`（「当前筛选下没有匹配的项目」）+`Copy.hintFilterAdjust`（「调整侧边栏筛选…」）+`.showAll`。只有 `:57-63` 的 `hasActiveFilters` 分支才是真正的筛选空状态。

**为什么是问题**

用户点的是侧栏「音频」，不是筛选。文案却说「筛选下没有匹配」「调整侧边栏筛选」，把原因指错了；用户会去找一个不存在的筛选条件。这是可用性问题，不是文案洁癖。

**建议做法**

- 把 `scopedNoResults()` 改成带 scope 参数：`scopedNoResults(for: sidebarSelection)`。
- 标题按范围生成：
  - 音频：「音频中暂无项目」
  - 视频：「视频中暂无项目」
  - 文档：「文档中暂无项目」
  - 网页：「还没有收藏网页」
- 说明改成「导入音频后会显示在这里」这类**下一步**，不要提筛选。
- 动作保留「查看全部」；如果该范围支持导入，可再加「导入…」。
- 只有 `hasActiveFilters == true` 时才用「当前筛选下没有匹配」+「清除筛选」。

**依据**

- ui-ux-pro-max `Feedback / Empty States`：Do 显示有帮助的信息和动作；Don't 空白屏；severity Medium。
- frontend-design：空状态文案要具体到当前上下文，不要用通用模板。
- 现有 `Copy` 体系已支持按范围生成（`emptyFolderInName` / `emptyTagInName`），照这个模式扩展即可。

**预计改动量**：S（1 个 resolver + 4–5 条 copy + 本地化）。

**验收**

- 音频/视频/文档/网页各 0 项、且无筛选：标题说对应范围，不出现「筛选」。
- 有筛选时仍显示筛选空状态和「清除筛选」。
- 深色 / 浅色各一张。

---

### P1-3 每张卡固定「5 个点 + 1 个空心方框」，照片不再是唯一重音

**位置**

- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Metadata.swift:28-39`（空色标）
- `:57-77`（未评 7pt `circle.fill`）
- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:71-102`（18pt pitch、112pt 元数据宽）
- 列表同款：`PhotoListView.swift:94-142`

**现状**

每张卡/每行固定画 5 个评分点和 1 个色标方框。未评分是 5 个 7pt 实心点；无色标是 14pt 空心方框。已评分/有色标的项也一样占这 6 个位置。

**为什么是问题**

这是**产品语言**，不是 bug；但它在静止态把「未设置」画得和「已设置」一样响。47 项里大多数未评分时，整屏是 282 个灰点 + 47 个空框，像骨架屏或省略号；照片的视觉重量被拉平。它也违背了「一屏一个视觉重音」——现在照片和元数据在抢。

**建议做法（二选一，推荐 A）**

- **A. 有值常驻，无值按需出现。** 已评分/有色标的卡保持现状；未评分/无色标的卡静止时不画这 6 个符号。鼠标 hover、键盘 focus 或选中时，再显示 5 个评分点 + 空色标，保留点阵语言和 24pt 命中格。列表行同理：未评分行静止不画点，hover/选中时出现。
- **B. 收成一个摘要符号。** 未评分只显示一个很淡的「—」或「未评」，不再排 5 个点；hover 展开 5 个可点目标。色标空框只在 hover 出现。

无论 A/B，都不要把评分功能藏掉：hover/focus 后必须能直接点，键盘可达，AX label 保留。

**依据**

- ui-ux-pro-max `visual-hierarchy`：用尺寸/间距/对比建立层级，不要只靠颜色；`data-density`：限制单屏信息密度；`whitespace-balance`：留白是层级的一部分。
- frontend-design：一个界面只留一个视觉重音；重复符号会把重音稀释。
- modern-web-guidance `color`：不能只靠颜色表达状态；空/满要有形状或出现方式的差异。

**预计改动量**：M（网格 + 列表 + hover/focus 状态 + 截图对比）。

**验收**

- 静止网格：未评分卡不再出现 5 个点；已评分卡仍能看到星级。
- hover 未评分卡：出现 5 个可点目标，点击可评分；移开消失。
- 列表：未评分行静止干净；hover/选中出现。
- 深色模式同样成立，不出现「hover 才看到、但对比不足」。

---

### P1-4 长文件名中间截断，没有全文入口

**位置**

- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem.swift:96-99`（`.byTruncatingMiddle`）
- `:245-248`（只设 stringValue / AX id，无 toolTip）
- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoCollectionItem+Layout.swift:187-191`（hover caption 只在 `!showFilename` 时出现）
- `ImageGallery/ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:40-72`（`lineLimit(1)` + `.truncationMode(.middle)`，无 `.help`）

**现状**

网格文件名中间截断；列表同样中间截断。网格的 hover caption 只在「文件名关闭」时显示；默认显示文件名时，长名被截断后没有任何 tooltip/全文入口。列表也没有 `.help`。根视图有 AX label（`rootView.setAccessibilityLabel(photo.filename)`），所以 VoiceOver 能读全名，但**视力用户**读不到。

**为什么是问题**

文档名通常把区分信息放在尾部（`..._V1.0.md`、`..._审查.pdf`）。中间截断后只剩「后期页...V1.0.md」「技术升...V1.0.md」，4–5 个汉字无法区分；用户只能打开或切到详情。窄抽屉下更严重。

**建议做法**

- 网格：在 `configure` 里设 `filenameLabel.toolTip = photo.filename`；或让 hover caption 在「文件名已显示但发生截断」时也出现，显示完整名。
- 列表：给名称 `HighlightedText` 加 `.help(photo.filename)`。
- 可选：选中后在窗口底部/标题副标题显示完整文件名，作为不依赖 hover 的入口。
- 不要为了全文把网格文件名改成两行；那会改变卡片高度和滚动位置，代价更大。

**依据**

- modern-web-guidance `responsive-table`：长文本单行截断必须有按需揭示全文的方式，不能只截断。
- ui-ux-pro-max quick-reference `truncation-strategy`：优先换行；必须截断时给 tooltip/expand。
- macOS 惯例：`NSView.toolTip` / SwiftUI `.help` 是标准全文入口。

**预计改动量**：S（2 个视图 + 1 个 hover 条件）。

**验收**

- 网格 hover 长文档名：出现完整文件名 tooltip；移开消失；不改变布局。
- 列表 hover 名称：同样出现 tooltip。
- VoiceOver 仍读完整文件名；键盘 focus 不依赖 hover。

---

### P1-5 Chrome popup 是冷蓝体系，和主应用没有品牌血缘

**位置**

- `ImageGallery/BrowserExtensions/Chrome/popup.css:1-9`（`--accent: #385d80`、`color-scheme: light`）
- `:30` 选中描边 `#557c9d`
- `:34` 选中标记 `#527b9b`
- `:43` 保存按钮 `#324e63`
- `:48` focus ring `#527b9b`

**现状**

popup 是冷蓝 + 暖白；主应用是暖棕 `InkPalette`（选中 `#AD7758`、链接 `#8A5A3C`、画布 `#F5F5F3`）。两边都叫 ImageGallery，但看起来像两个产品。

**为什么是问题**

扩展是用户第一次接触产品的界面之一；冷蓝会把「暖纸相册」的记忆点打断。它也是上一轮 P0-5「单一强调色」没有覆盖到的界面。

**建议做法**

- 把 popup 的强调色映射到暖棕家族：
  - 主按钮底：`#8A5A3C`，白字（需实测 ≥4.5:1）；
  - 选中描边 / focus ring：`#8A5A3C`（对 `#fbfaf7` ≥3:1）；
  - 选中标记底：`#AD7758` + 近黑字，或 `#8A5A3C` + 白字；
  - hover：比主色深/浅一档，不要回到蓝。
- 保留红色只给错误/危险；不要给「保存」用红色。
- 背景继续用暖白 `#fbfaf7`，和主应用画布同一家族。

**依据**

- frontend-design：color commitment——一个产品一套强调色；第二套强调色会稀释识别。
- modern-web-guidance `color`：正文 4.5:1、大字/图标/UI 边界 3:1；不能只靠颜色表达状态。
- ui-ux-pro-max `visual-hierarchy`：强调色只给最重要的动作。

**预计改动量**：S（1 个 CSS 文件 + 浅色截图 + 对比度实测）。

**验收**

- popup 浅色下不再出现冷蓝；主按钮/选中/焦点都是暖棕。
- 主按钮白字 ≥4.5:1；选中描边/焦点环 ≥3:1。
- 与主应用并排截图，像同一个产品。

---

### P1-6 Chrome popup 两个同权重通栏主按钮

**位置**

- `ImageGallery/BrowserExtensions/Chrome/popup.html:26`（`#save-page`）
- `:31`（`#save`）
- `ImageGallery/BrowserExtensions/Chrome/popup.css:43-46`（两个都走 `.save`）

**现状**

「保存当前网页」和「保存到 ImageGallery」都是 42px 高、全宽、深蓝底白字，视觉权重完全相同；中间只隔了「全选 / 优先较大图片」。0 张图时第二个 disabled，第一个仍 enabled；有图时两个都 enabled，两个都在抢主操作。

**为什么是问题**

一屏出现两个 primary CTA，用户必须先读文案才知道区别；这会让「保存到 ImageGallery」这个真正的目标动作失去唯一性。禁用态虽然能区分，但布局上仍是两根同样的深色条。

**建议做法**

- 只保留一个 filled primary：推荐底部「保存到 ImageGallery」；「保存当前网页」降为描边/文字按钮（仍保持 42px 高、整行可点）。
- 如果产品上「保存当前网页」才是主操作，就反过来；**不要两个都 filled**。
- 用一条分隔线或 12–16pt 间距把「保存网页」和「保存选中图片」分成两个动作组。
- disabled 态保持现在的浅灰底深灰字，不要用低对比白字。

**依据**

- ui-ux-pro-max quick-reference `primary-action`：每屏只有一个主 CTA。
- frontend-design：视觉层级靠尺寸/填充/位置，不靠两个同款按钮。
- modern-web-guidance `color`：填充色的面积就是权重；两个全宽填充等于两个主操作。

**预计改动量**：S（1 个 class + 1 处 HTML class + 截图）。

**验收**

- 有图/无图两种状态：只有一个 filled 按钮；另一个是描边/文字。
- 两个动作仍可键盘到达，focus ring 清楚。
- 0 图时「保存到 ImageGallery」disabled 明确，不误导。

---

## 4. P2：锦上添花

### P2-1 列表「文件类型」列与文件名尾部扩展名重复

**位置**：`PhotoListView.swift:144-153`；名称列 `:40-72`

**现状**：名称已经显示 `xxx.md` / `xxx.pdf`，最后一列又用 88pt 重复 `MD` / `PDF` / `JPG`。

**问题**：这是纯重复信息，却占走 88pt；1140pt 窗口下名称列被压到中间截断，而类型列还在重复名称里已有的内容。

**建议**：默认隐藏该列；或在「显示」菜单里做成可选项；或只在类型与扩展名不一致时显示（例如网页、音频）。如果保留，改成图标 + tooltip，不再用 88pt 文本列。

**依据**：ui-ux-pro-max `data-density` / `truncation-strategy`；frontend-design「删掉不携带信息的元素」。

**改动量**：S。

**验收**：名称列变宽；列表不再重复 MD/PDF；类型仍可在详情/菜单看到。

---

### P2-2 工具栏右侧四连图标缺少组内节奏

**位置**：`PhotosMainWindowView+Toolbar.swift:144-168`

**现状**：import（托盘向下箭头）、export（托盘向上箭头）、delete、bell 四个 14pt 图标紧排在一个 `PhotosToolbarCluster` 里；import/export 只差箭头方向，delete 是破坏性动作，和中性动作没有分隔。

**问题**：四个图标等权，扫描成本高；破坏性动作紧贴中性动作，误点风险增加。注意：**不是「没分组」**，而是「组内没有二次分层」。

**建议**：在 import/export 与 delete/bell 之间加 `Divider` 或 8pt 间距；或把 import/export 合成一个带文字的「导入/导出」菜单。保持现有 help / accessibilityLabel / 命中格，不要缩小图标（你之前明确否决过 13pt/28×28）。

**依据**：ui-ux-pro-max `visual-hierarchy` / `icons`；modern-web-guidance `icons`（图标要可识别、有可访问名称）。

**改动量**：S。

**验收**：1140pt 工具栏不换行、不增高；能一眼看出「导入/导出 | 删除/通知」两组。

---

### P2-3 Chrome popup 没有深色模式

**位置**：`popup.css:1-9`（`color-scheme: light`）、`:11`、`:43`、`:47-48`

**现状**：popup 硬编码浅色；浏览器/系统深色时仍是暖白底 + 深蓝按钮。主应用支持深色，扩展不支持。

**问题**：夜间从深色浏览器点开扩展，会突然闪一块亮白；跨界面一致性断掉。

**建议**：`color-scheme: light dark`；用 `@media (prefers-color-scheme: dark)` 切一套 token：纸底 `#242423`、主文字 `#F2EFE9`、次文字 `#B8B4AC`、暖棕提亮到 `#C88764`；主按钮/焦点环单独测 4.5/3:1。不要简单反色。

**依据**：modern-web-guidance `dark-mode`（`color-scheme` 声明、深色单独测对比）；ui-ux-pro-max `color-dark-mode`（深色用去饱和/更亮色调）。

**改动量**：M（token + 深色对比实测）。

**验收**：强制深色下 popup 为暖深灰，不是纯黑；文字/按钮/焦点环达标；浅色不回归。

---

## 5. 总表

| 优先级 | 位置（文件:行号） | 现状 | 问题 | 建议做法 | 依据 | 预计改动量 |
|---|---|---|---|---|---|---|
| P1 | `PhotosMainWindowView.swift:180-192`；`PhotosMainWindowView+Presentation.swift:10-34`；`:147-167` | 筛选抽屉固定 320pt，与主内容并排；1140 窗口下网格 3 列，长名截到 4–5 字 | 次级筛选改变主工作面几何，照片排列和文件名可读性一起丢失；无宽度断点/Esc/焦点返回 | 宽窗常驻 300–320；窄窗改覆盖式抽屉/popover + scrim；复用 `LibraryInspectorPresentationPolicy`；Esc 关闭、焦点回到筛选按钮 | responsive-design；navigation-drawer；dialog；drawer-usage；data-density | M |
| P1 | `LibraryEmptyStatePresentation.swift:102-103`、`:114-121`；`PhotosMainContentView+EmptyState.swift:13-31` | 音频/视频/文档/网页 0 项且无筛选，仍显示「当前筛选下没有匹配」+「调整侧边栏筛选」 | 把「范围为空」错误归因成「筛选无匹配」，用户会去找不存在的筛选 | 按 scope 生成标题/说明；只有 `hasActiveFilters` 才用筛选文案；动作保留「查看全部」/「导入…」 | Empty States；frontend-design 具体语境 | S |
| P1 | `NativePhotoCollectionItem+Metadata.swift:28-39`、`:57-77`；`NativePhotoCollectionItem+Layout.swift:71-102`；`PhotoListView.swift:94-142` | 每卡固定 5 个 7pt 灰点 + 14pt 空心方框；已评/未评都占位 | 47 项=282 个点+47 个空框，像骨架/省略号；照片不再是唯一重音 | A：有值常驻，无值 hover/focus/选中出现；B：未评收成一个「—」，hover 展开五颗。保留 24pt 命中与点阵语言 | visual-hierarchy；data-density；whitespace-balance；frontend-design 单一重音 | M |
| P1 | `NativePhotoCollectionItem.swift:96-99`、`:245-248`；`NativePhotoCollectionItem+Layout.swift:187-191`；`PhotoListView.swift:40-72` | 网格/列表中间截断；网格 hover caption 只在文件名关闭时出现；无 tooltip | 长文档名只剩 4–5 个汉字，尾部区分信息丢失；视力用户无全文入口 | 网格 `filenameLabel.toolTip = photo.filename`；列表 `.help(photo.filename)`；或 hover caption 在截断时也显示；保留 AX label | responsive-table；truncation-strategy；macOS tooltip | S |
| P1 | `popup.css:1-9`、`:30`、`:34`、`:43`、`:48` | 冷蓝 `#385d80`/`#324e63` + 暖白；主应用暖棕 | 扩展像另一个产品，打断「暖纸相册」品牌记忆 | 聚焦色/选中/主按钮改暖棕（`#8A5A3C` / `#AD7758`），白字/近黑字实测 4.5/3:1 | frontend-design 单一强调色；color；visual-hierarchy | S |
| P1 | `popup.html:26,31`；`popup.css:43-46` | 两个 42px 全宽深蓝按钮同权重 | 两个 primary CTA 抢注意力，目标动作失去唯一性 | 只保留一个 filled（推荐「保存到 ImageGallery」）；另一个描边/文字；分组加分隔 | primary-action；frontend-design；color | S |
| P2 | `PhotoListView.swift:144-153`；名称列 `:40-72` | 名称含扩展名，最后一列再重复 MD/PDF/JPG，占 88pt | 纯重复信息，挤占名称列，加剧截断 | 默认隐藏该列/做成可选项/只在类型不一致时显示；或改图标+tooltip | data-density；truncation-strategy | S |
| P2 | `PhotosMainWindowView+Toolbar.swift:144-168` | import/export/delete/bell 四个 14pt 图标紧排；import/export 只差箭头；delete 无分隔 | 等权扫描成本高，破坏性动作紧贴中性动作 | import/export 与 delete/bell 之间加 Divider/8pt；或合成「导入/导出」菜单；不缩小图标 | visual-hierarchy；icons | S |
| P2 | `popup.css:1-9`、`:11`、`:43`、`:47-48` | `color-scheme: light`，硬编码浅色 | 深色浏览器打开会闪亮白；与应用深色不一致 | `color-scheme: light dark` + `prefers-color-scheme` token；深色纸底 `#242423`、暖棕 `#C88764`，单独测对比 | dark-mode；color-dark-mode | M |

### 5.1 实施状态（2026-12-03）

| 项 | 状态 | 落地与验证 |
|---|---|---|
| P0 补记 | 已修 | popup 深色主按钮原白字 on `#C88764` 为 2.96:1；`--on-accent:#1C1C1B` 后 5.77:1；浅色白字 on `#8A5A3C` 保持 5.82:1 |
| P1-1 | 已完成 | 新增 `FilterInspectorPresentationPolicy`（5 列、8pt 间距、32pt 边距）；`shouldPresentInline` 决定并排或右对齐 overlay；overlay 带 scrim、focusable、Esc；主内容 `.disabled` + `.accessibilityHidden`；关闭后还原 previous responder |
| P1-2 | 已完成 | `LibraryEmptyStatePresentation.resolve` 按 scope 生成标题/图标/提示；智能文件夹带名字；新增 3 个单测；证据 `docs/evidence/p1a-empty-state-2026-12-03/` |
| P1-3 | 已完成 | 网格/列表的空评分、空色标只在 hover / focus / selected 时出现；有值常驻；列表 hover 用 140ms 延迟清除；保留既有命中区与点阵语言 |
| P1-4 | 已完成 | 网格 `filenameLabel.toolTip = photo.filename`；列表 `.help(photo.filename)`；中间截断保留，但全文可查 |
| P1-5 | 已完成 | popup 冷蓝改为暖棕 token；主按钮浅色 `#8A5A3C` 白字 5.82:1，深色 `#C88764` 近黑字 5.77:1；Chrome / Safari 同步 |
| P1-6 | 已完成 | 只保留一个 filled 主操作「保存到 ImageGallery」；「保存当前网页」改 `.save-secondary` 描边次要按钮 |
| P2-1 | 已完成 | 删除列表「文件类型」TableColumn；1140 窗口下最后一列被裁切的问题随列删除消失；名称列获得空间 |
| P2-2 | 已完成 | import/export 与 delete/bell 之间加 16pt `Divider`；图标尺寸、help、accessibilityLabel、命中格不变 |
| P2-3 | 已完成 | `color-scheme: light dark` + 深色 token；Chrome / Safari popup 同步；证据 `docs/evidence/p1-popup-2026-12-03/` |
| 设置页 P2 | 已完成（另有报告） | 分组标题 14pt、行垂直对齐、浏览器帮助链接；见 `docs/reviews/ImageGallery-settings-polish-plan-2026-12-02.md` |

**验证**：`xcodebuild ... -derivedDataPath /tmp/ig-final-dd build` → `BUILD SUCCEEDED`；扩展契约 `test_browser_extension_contracts.py` 36/36、`test_web_extension_contracts.py` 16/16（`CLANG_MODULE_CACHE_PATH` / `SWIFT_MODULE_CACHE_PATH` 指到 /tmp）。XCTest 运行时仍受沙箱 PTY 限制（`openpty Operation not permitted`），沿用构建 + 实拍结论。

---

## 6. 原施工顺序与验收（已执行）

### 6.1 施工顺序

以下顺序已按 P1-A → P1-B → P1-C → P2 执行；每批构建并实拍确认后再进入下一批。

1. **P1-A 低风险文案/入口**：P1-2 空状态 + P1-4 文件名 tooltip。改动小，先验证构建和截图流程。
2. **P1-B 网格主体性**：P1-3 元数据按需出现 + P1-1 筛选抽屉响应式。这两条会改变主界面观感，放在一起看整体。
3. **P1-C 扩展一致性**：P1-5 暖棕品牌 + P1-6 单一主按钮。一个 CSS 文件，浅色截图 + 对比度实测。
4. **P2**：P2-1 列表类型列 → P2-2 工具栏节奏 → P2-3 扩展深色。

### 6.2 验收截图（原计划清单）

- `main-1140-grid-rest.png`：静止网格，未评分卡不再有 5 个点。
- `main-1140-grid-hover.png`：hover 未评分卡，出现 5 个可点目标。
- `main-1140-list.png`：列表未评分行干净；名称列变宽。
- `filter-open-1140.png`：筛选打开后网格仍 5 列/文件名可读。
- `filter-open-900.png`：窄窗覆盖式抽屉 + scrim；Esc 后焦点回到筛选按钮。
- `empty-audio.png` / `empty-docs.png`：范围文案正确；有筛选时仍是筛选文案。
- `popup-light.png` / `popup-dark.png`：暖棕、一个 filled 主按钮；深色单独测对比。
- `longname-tooltip.png`：长文档名 hover 显示完整名。

### 6.3 构建/验证

- 构建沿用：
  `xcodebuild -project ImageGallery/ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ig-mainwindow-dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='-disable-sandbox' build`
- 末次构建 `/tmp/ig-final-dd`：**BUILD SUCCEEDED**。
- 扩展契约 36/36 + 16/16 通过；XCTest 运行时仍受沙箱 PTY 限制（`openpty Operation not permitted`），沿用上一轮结论：以构建成功 + 真机截图 + Accessibility Inspector 为主。
- 实际落盘证据：`docs/evidence/p1a-empty-state-2026-12-03/`、`docs/evidence/p1-popup-2026-12-03/`、`docs/evidence/p2-settings-2026-12-03/`。
- 每批改完必须重新截图，不靠代码想象。

---

## 7. 没有列为问题的（避免误伤）

1. **空状态 CTA 的灰色**：窗口失焦导致，实际是 `.borderedProminent` regular；不改。
2. **工具栏「没分组」**：已经有 `library.primaryActions` / `library.browseControls` / `library.thumbnailZoom` / `library.selectionActions` 四个系统 slot；只做 P2 组内节奏。
3. **列表 inset 白底圆角行**：原生 `Table` 呈现；不改。
4. **评分 18×24 横向命中区**：上一轮 P0-3 的已知产品取舍，旧报告 §8.4 明确记录；本轮不重开 P0。若未来要回 AA，改回 24pt pitch + 120 列宽即可。
5. **空色标方框**：是产品语言，不是 bug；P1-3 只建议「无值时按需出现」，不删功能。
6. **文档筛选 4 项下方大空白**：网格自然左对齐，不是布局错误；本轮不列。
7. **popup 42px 高按钮**：桌面指针环境，不按 44pt 触摸硬线判 P0。
8. **动效**：现有 hover lift 0.12s、文档转场 0.28s 已尊重 reduceMotion；本轮没有发现需要新列的动效问题。检索过 `motion`，但不硬造问题。

---

## 8. 代码核对附注（不计入 P1 数）

`shouldUseBatchInspectorDrawer` 只返回 `isBatchInspectorPresented && mode.contentMode == .library`（`PhotosMainWindowView+Presentation.swift:59-61`），**没有读** `isBatchInspectorDrawerPresented`。而 `synchronizeBatchInspectorPresentation()` 把 `LibraryInspectorPresentationPolicy.shouldShowDrawer` 的结果写进 `isBatchInspectorDrawerPresented`（`:73-89`）。从代码路径看，这个策略值没有参与「是否显示抽屉」的判断，批量详情抽屉可能在窄窗仍常驻。

这是功能性/响应式问题，不是本轮审美主表项；建议做 P1-1 时一并确认，避免只修筛选抽屉、留下批量抽屉同样的问题。本轮未改，也未把它计入 P1 数量。

---

## 9. 参考检索记录

### modern-web-guidance（8 组 search + retrieve）

| 查询 | 命中 | 用在哪 |
|---|---|---|
| `responsive data table` | `responsive-table` | P1-4 截断全文；P2-1 列密度 |
| `dialog modal focus` | `dialog` | P1-1 覆盖式抽屉的焦点/Esc |
| `dark mode color contrast` | `color` / `dark-mode` | P2-3 深色；P1-5 对比 |
| `reduced motion animation` | `motion` | §7 动效未列问题 |
| `responsive grid layout` | `responsive-design` | P1-1 按容器宽度适配 |
| `icon button accessible label` | `icons` | P2-2 工具栏图标 |
| `navigation drawer` | `navigation-drawer` | P1-1 宽屏常驻/窄屏抽屉 |
| `empty state` | 无直接 empty-state 指南 | 不硬引；空状态用 ui-ux-pro-max |

### ui-ux-pro-max

- product 查 `macOS photo library manager professional`、`photo management`：**0 条**，所以不声称有品类数据库依据。
- style 查 `warm paper editorial library`：命中 `e-ink-paper`，用作 §2.3 的纸感参考。
- UX 查 `empty state`：命中 `Feedback / Empty States`，用于 P1-2。
- UX 查 `visual hierarchy`：只命中 Hover States / Breadcrumbs（Web），不硬套到 macOS 网格；层级判断改用 quick-reference 的 `visual-hierarchy` / `data-density` / `whitespace-balance`。
- UX 查 `adaptive layout`：只命中 Web fixed positioning / stacking context，不适用。
- swiftui 查 `sidebar inspector adaptive layout`、`grid item metadata hierarchy`：**0 条**，不声称有 SwiftUI 栈依据。

---

**实施状态：P0 原审查 0 条 + 补记 1 条已修；P1 6 条、P2 3 条全部完成。** 构建通过，扩展契约通过；详见 §5.1。
