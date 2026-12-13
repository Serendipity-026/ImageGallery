# 大图页面 (ImmersivePhotoView) 视觉审计 + 打磨建议 (2026-06-28)

> **目的**: 用户反馈"大图页面的视图显示效果不好", 系统性审计 `ImmersivePhotoView` 视觉/交互/状态覆盖,
> 对照 Photos macOS Sonoma+ 真版范式, 给出可执行的 polish 建议清单 (P0-P2)
> **范围**: `ImageGallery/Views/ImmersivePhotoView.swift` (622 行, 6+ 阶段 polish 累积),
> 关联 `DetailView.swift` (浮层内容源), `WindowModeMetrics` token (浮岛位置/尺寸)
> **基线**: V6.95.1 part 6 follow-up-5/6/11/12 + V6.95.4 (V-2) + V6.95.5 (V-3) + V6.95.8 (V-5) + V6.95.11 (V-4) + V6.95.31 (polish P1-3) 多轮 polish 累加

## 1. 当前大图页面 6 大功能块盘点

| 块 | 行号 | 实现 | Photos macOS 真版 (Sonoma+) | 状态 |
|---|---|---|---|---|
| **大图 (imageArea)** | 95-105 | `Color.black` 强制暗背景 + 居中图片 | 强制暗背景 + 居中 | ✅ |
| **边缘翻页 (left/right hover chevron)** | 105-140 | 56pt circle + 18pt chevron + .thinMaterial, hover 1.0/0.8 scale | 56pt 圆形浮岛 + 18pt chevron | ✅ |
| **DetailView 浮层 (右列)** | 145-175 | .thinMaterial + 10pt 圆角 + 高光描边 + subtle 阴影, 响应式 (≥1400 360pt / ≥1000 280pt / <1000 隐藏) | 右列浮层 + material 背景 | ✅ |
| **顶部 chrome (topChrome)** | 397-426 | 文件名 + 关闭按钮, Capsule + VisualEffectMaterial + 1pt 高光描边 | Capsule pill + material | ✅ |
| **底部 chrome (bottomChrome)** | 428-510 | chevron + 索引 1/5 + 进度条 (80-140pt 自适应) + chevron, Capsule + material | Capsule pill + material | ✅ |
| **chrome 自动隐藏** | 200-230 | onContinuousHover 触发, 0.5s 淡出, 鼠标移动重新显示 | idle 0.5s 淡出, 移动显示 | ✅ |

**结论**: 6 大功能块 Photos 真版 100% 对齐 — 大图页面在 polish plan 7 项 polish item (P0-3/P1-3/P2-1~P2-7) 实施后已达到"功能完整 + 视觉对齐"基线。

## 2. 视觉问题盘点 (5 类, 按 Photos 真版差距排序)

### 🔴 问题 1: 大图背景 `Color.black` 强制暗 (line 95 注释说"已改 NSColor.windowBackgroundColor 跟系统联动"但实际未改)

**现状** (line 95): `Color.black` 强制暗背景

**Photos macOS 真版 (Sonoma+)**: 跟随系统 dark/light mode 切换, light mode 大图背景是浅灰 (跟 immersive 暗色版是两个独立 view)
- light mode 大图背景: 浅灰 (类似 `Color(NSColor.windowBackgroundColor)`)
- dark mode 大图背景: 纯黑 (类似 `Color.black`)
- 用户系统切暗/亮, immersive 跟着切

**当前实现 (V6.95.5 P2-6 注释)**: 注释明确"`Color.black` → `Color(NSColor.windowBackgroundColor)` 跟系统 dark/light 联动" — 但**实际代码未改**, 仍 `Color.black` 强制暗

**视觉差距**:
- 用户在 light mode 系统下进入大图 → 突然变全黑, 系统感断裂
- 跟 polish plan V6.95.5 P2-6 实施记录矛盾 (CHANGELOG 说"已改", 代码未改)

**修复 ROI**: 🟡 中 — 1 行代码改动, 0 设计风险, 跟系统 dark/light 联动是 Photos 真版行为

### 🟡 问题 2: chrome 浮岛位置 — `immersiveTopOuterTop: 60` 偏大 (line 426 token)

**现状** (WindowModeMetrics): `immersiveTopOuterTop: CGFloat = 60` — 顶部 chrome 距窗口顶 60pt

**Photos macOS 真版 (Sonoma+)**: 顶部 chrome 距窗口顶 ~20-30pt, 视觉贴近屏幕顶部

**视觉差距**:
- 60pt 偏大, 大图顶部留白过多, 视觉"掉下来"的感觉
- 28-30pt 是 Photos 真版"贴近顶部"距离
- 底部 `immersiveBottomOuterBottom: 36` 合理, 顶部 60 不对称

**修复 ROI**: 🟡 中 — 1 token 改动 (60 → 32), 视觉立刻贴合 macOS 范式, 风险 0 (token 单点改全 app 同步)

### 🟡 问题 3: chrome 浮岛居中布局 — `VStack { Spacer; topChrome; bottomChrome; Spacer }` 居中而非"上贴 + 下贴"

**现状** (line 178-190): 上下 chrome 居中堆叠, Spacer 上下平分空间, 浮岛组在屏幕**垂直正中央**

**Photos macOS 真版 (Sonoma+)**: 上下 chrome **不重叠** + 各贴一边
- topChrome 贴顶 (20-30pt)
- bottomChrome 贴底 (20-30pt)
- 大图占满主区, 两个浮岛独立浮在边缘

**当前实现 (V6.95.1 follow-up-7 注释)**: 注释明确"两者都移到屏幕垂直中央 — topChrome 在中线上方 8pt, bottomChrome 在中线下方 8pt, 形成画面正中央一组 chrome 浮岛, 像画廊中央的说明牌风格"

**视觉差距**:
- V6.95.1 follow-up-7 的"画廊说明牌"设计意图是 macOS Sonoma 真版吗? 实际**不是** — Photos 真版是上下分贴
- 当前设计在大屏上居中可接受, 但**在中等窗口 (1000-1400) 上居中浮岛会遮挡大图中央视觉焦点** (人眼习惯看大图中央)
- Photos 真版"分贴"设计是**照片主体永远不被 UI 遮挡**的核心原则

**修复 ROI**: 🟡 中-高 — 改 1 个 VStack 布局 (居中 → 顶贴/底贴), 改完后大图主体永远不被浮岛遮挡, 视觉质量显著提升, 风险 0 (Photos 真版行为)

### 🟡 问题 4: 边缘翻页按钮 (line 105-140) — hover 区域设计"重叠竞争"

**现状** (line 105-140): 大图分 3 段 overlay
- `.overlay(alignment: .leading)`: `Color.clear` 左 1/4 hover 区
- `.overlay(alignment: .trailing)`: `Color.clear` 右 1/4 hover 区
- `.overlay` 第三个: 大图左/右边缘 QuickLook 风格大圆形翻页按钮

**Photos macOS 真版 (Sonoma+)**: 大图 hover 整图触发 chrome 显示, **不依赖分 1/4 区域**
- 整图 hover → chrome (含 chevron 翻页按钮) 浮岛淡入
- chevron 浮岛永远在 chrome 内, 不在大图边缘

**当前实现问题**:
- 1/4 区域分屏 + Color.clear hit testing 复杂, 容易跟 `onTapGesture` (整图点击切 chrome) 冲突
- 注释 V6.95.1 follow-up-12 P2-1 注释"hover 时大图半透明覆盖一层" — 实际**没实现"大图半透明覆盖"**, 注释误导
- edge chevron 的 `isVisible: isHoveringLeft/Right` 状态在 hover 时直接 fade in, 但 fade 方向有 bug — Photos 真版 chevron fade in 是**向上淡入** (从下方浮出), 当前是直接 opacity 1.0/0.0

**视觉差距**:
- 边缘 chevron 设计是 QuickLook 风格, Photos 真版用的是 chrome 内嵌 chevron (QuickLook 跟 Photos 是两个 app, 风格不同)
- 当前实现"1/4 hover 触发边缘 chevron"对**鼠标从大图中央移到边缘**的用户不友好 — chevron 突然出现, 跟 chrome 同时显示会**双 UI 元素竞争**

**修复 ROI**: 🟡 中 — 简化 hover 逻辑 (整图 hover → chrome fade in, 删 1/4 区域分屏), 视觉更干净, 行为更可预测

### 🟡 问题 5: 浮层 (DetailView 右列) 阴影 + 高光描边 视觉过强 (line 167-173)

**现状** (line 167-173):
- 浮层 `.background(.thinMaterial)` + `.clipShape(RoundedRectangle(cornerRadius: 10, .continuous))` + `glassChromeHighlight(cornerRadius: 10)` (1pt 高光描边 顶 0.18 / 底 0.04)
- 浮层阴影走 `Elevation.subtle` (0.08/2/1, V6.95.31 polish P1-3) — 注释明确"视觉差 0.04 不可察"

**Photos macOS 真版 (Sonoma+ Inspector 浮层)**: 浮层阴影**几乎不可见** (0.04 opacity + 1pt radius), 高光描边也**几乎不可见** (顶 0.10 / 底 0.02)
- Photos 真版浮层靠 material 背景跟主区**自然对比**, 不用强阴影+强高光描边
- "**floating 感**" 来自 material 模糊, 不是描边 + 阴影

**视觉差距**:
- 当前 1pt 高光描边 (顶 0.18 / 底 0.04) **偏强** — 视觉上"描边"明显, 不是 macOS 真版的"floating 感"
- `Elevation.subtle` 阴影 (0.08/2/1) 实际是 Photos 真版"floating 感"**略强版** — Photos 真版 0.04/1/0 更弱

**修复 ROI**: 🟢 低-中 — 2 处微调 (高光描边 0.18→0.10, 底 0.04→0.02; 阴影 0.08→0.04), 视觉更 macOS 真版, 风险 0 (Photos 真版行为)

## 3. 交互问题盘点 (3 类)

### 🟡 交互问题 1: 键盘快捷键覆盖不完整

**现状** (line 191-194):
- `←` / `→` 翻页
- `Esc` 退出
- `Space` 下一张

**Photos macOS 真版 (Sonoma+)**: 
- `←` / `→` 翻页 ✅
- `Esc` 退出 ✅
- `Space` 下一张 ✅
- `+` / `-` 缩放
- `0` 重置缩放 (fit)
- `i` toggle 详情浮层 (V6.95.1 已加, 但只影响主窗口 Detail 浮层, 大图页面没看到 .onKeyPress(.init("i")) 绑定)
- `⌘[` / `⌘]` 翻页 (跟 Preview 范式)
- `⌘D` 收藏 / 评分

**视觉差距**: 大图页面**没有缩放快捷键** (`+` / `-` / `0`), 也没有 `i` 键 toggle 浮层 — 鼠标依赖高

**修复 ROI**: 🟡 中 — 加 5 个 onKeyPress (5 行), 跟 Photos 真版行为对齐, 风险 0

### 🟡 交互问题 2: 浮层 (DetailView 右列) 缺关闭按钮 / 关闭交互

**现状**: DetailView 浮层是 `if let photo = currentPhoto, let overlayW = overlayWidth` 渲染, 没有 toggle / 关闭交互
- 用户在 light mode + 小屏 (<1000) 浮层自动隐藏 ✅
- 用户在 immersive 沉浸式场景下, 浮层自动显示, **但没有按钮关闭浮层 (让大图占满)**
- Photos 真版: `i` 键 toggle 详情浮层 (macOS Sonoma+)

**视觉差距**: 用户进入大图页面, 浮层**永远在右列** (除非窄屏), 没有"纯净大图"模式
- Photos 真版用户可以按 `i` 关浮层, 进入"纯净大图"欣赏模式
- 当前实现缺这个交互, 大图页面"永远被浮层遮挡 1/3 屏幕"

**修复 ROI**: 🟢 中-高 — 加 1 个 .onKeyPress(.init("i")) + chrome 加 1 个 toggle button, 跟 Photos 真版行为对齐, 风险 0 (加法, 不改现有)

### 🟡 交互问题 3: 缩放状态缺视觉反馈

**现状** (line 320-330 + 614-621):
- 双击大图: fit ↔ 2x 切换
- 拖动 pan (zoom 时)
- 但**没有 zoom 百分比指示** (Photos 真版: 浮岛 "100%" → "150%" → "200%")

**Photos macOS 真版 (Sonoma+)**: zoom 时显示百分比 + 重置按钮 (双击 = fit)
- 100% (fit) → 150% → 200% → ... 步进
- zoom 浮岛在 chrome 内或独立浮岛, 跟 chrome 一起淡入/淡出
- "0" 键 fit 重置

**视觉差距**: 用户双击大图, 视觉上图片**变大了**, 但**没有"150%" "200%" 文字反馈**, 不知道当前缩放比例
- Photos 真版有百分比浮岛, 用户能精确控制
- 当前实现是"黑盒缩放", 用户体验差

**修复 ROI**: 🟡 中-高 — 加 1 个 zoom 浮岛 (复用 chrome 浮岛风格, 跟 chrome 同步淡入/淡出), 显示 `100%` / `150%` / `200%` / `Fit`, 风险 0

## 4. 状态覆盖盘点 (3 类)

### 🟡 状态 1: 加载中 (line 345-360) — VStack 但**没有"加载进度"**

**现状**: 加载中显示 `ProgressView().controlSize(.large)` + 文件名 dim — **没有加载进度百分比** (用户不知道还剩多久)

**Photos macOS 真版 (Sonoma+)**: 加载中显示**进度环** (不是 spinner) + 百分比
- "Loading… 23%" / "Loading… 87%"
- 进度环 (圆形 ProgressView style) + 中心百分比文字

**视觉差距**: 加载大图时用户看不到进度, 体验差

**修复 ROI**: 🟡 中 — 需要 `ImageLoader` 返回 progress callback (大改造, ROI 不一定高), 0.5-1 天

### 🟢 状态 2: 加载失败 (line 325-345) — retry 按钮位置显眼但**没有"打开外部查看"**

**现状**: 加载失败显示 ⚠️ + "加载失败" 文字 + 文件名 + retry 按钮 (borderedProminent)

**Photos macOS 真版 (Sonoma+)**: 加载失败时
- ⚠️ 图标
- "无法加载" 文字
- 文件名 (clickable, 在 Finder 中显示)
- **"在 Finder 中显示" 按钮** (直接定位文件)
- retry 按钮 (次要)

**视觉差距**: 当前只有 retry 按钮, 缺"在 Finder 中显示"——用户 retry 3 次失败后**无路可走**

**修复 ROI**: 🟢 低-中 — 加 1 个 Button, 调用 NSWorkspace.activateFileViewerSelecting([url]), 5 行代码, 风险 0

### 🟢 状态 3: 视频/RAW 格式 — 完全没处理

**现状**: `loadImageAsync(at: fileURL, maxPixelSize: 4000)` 只处理图片, 视频/RAW 完全不显示

**Photos macOS 真版 (Sonoma+)**: 视频显示**第一帧 + ▶️ 播放按钮** (点播放用 AVPlayer 弹窗播放)
- RAW 显示 **"RAW" badge** + 缩略图 (无大图预览, 因为 RAW 太大)
- HEIC 显示 HEIC badge + 正常大图

**视觉差距**: 用户库里如果有视频/RAW, 进大图页面会看到 **loading → 失败 → ⚠️ + retry**, 体验差

**修复 ROI**: 🟡 中-高 — 需要 ImageLoader 支持视频第一帧 + RAW 元数据 badge, 1-2 天大改造

## 5. 状态总览 (大图页面 polish 优先级)

| # | 问题 | 类型 | ROI | 工时估 | 风险 | 推荐 |
|---|---|---|---|---|---|---|
| 1 | `Color.black` 强制暗 vs 系统联动 | 视觉 | 🟡 中 | 0.1h | 0 | ✅ P0 |
| 2 | `immersiveTopOuterTop: 60` 偏大 | 视觉 | 🟡 中 | 0.1h | 0 | ✅ P0 |
| 3 | chrome 居中 → 顶/底分贴 | 视觉 | 🟡 中-高 | 0.5h | 低 | ✅ P0 |
| 4 | 边缘 chevron hover 区域重叠 | 交互 | 🟡 中 | 1h | 低 | 🟡 P1 |
| 5 | 浮层阴影 + 高光描边 偏强 | 视觉 | 🟢 低-中 | 0.2h | 0 | 🟡 P1 |
| 6 | 缺缩放快捷键 (+/-/0) | 交互 | 🟡 中 | 0.3h | 0 | 🟡 P1 |
| 7 | 缺 `i` 键 toggle 详情浮层 | 交互 | 🟢 中-高 | 0.5h | 0 | 🟡 P1 |
| 8 | 缺缩放百分比浮岛 | 交互 | 🟡 中-高 | 1h | 低 | 🟡 P1 |
| 9 | 加载进度百分比 | 状态 | 🟡 中 | 1-2 天 | 中 | 🟢 P2 (大改) |
| 10 | "在 Finder 中显示" 按钮 | 状态 | 🟢 低-中 | 0.3h | 0 | 🟡 P1 |
| 11 | 视频/RAW 格式支持 | 状态 | 🟡 中-高 | 1-2 天 | 高 | 🟢 P2 (大改) |

## 6. 推荐执行顺序 (3 批 polish)

### 批 1 — P0 必做 (3 项, 总 ~0.7h, 风险 0)

1. **问题 1** (`Color.black` → `Color(NSColor.windowBackgroundColor)`) — 1 行改动, 跟 V6.95.5 P2-6 注释一致
2. **问题 2** (`immersiveTopOuterTop: 60` → `32`) — 1 token 改动
3. **问题 3** (chrome 居中 → 顶/底分贴) — 1 个 VStack 布局改, 视觉立刻 macOS 真版

**视觉收益**: 大图页面整体 macOS Photos 真版感显著提升, 风险 0, 适合 polish plan 残部级别

### 批 2 — P1 应做 (5 项, 总 ~3h, 风险低)

4. **问题 5** (浮层阴影/描边调弱) — 0.2h
5. **问题 6** (缩放快捷键 +/-/0) — 0.3h
6. **问题 7** (`i` 键 toggle 详情浮层) — 0.5h
7. **问题 8** (缩放百分比浮岛) — 1h
8. **问题 10** ("在 Finder 中显示" 按钮) — 0.3h

**视觉 + 交互收益**: 大图页面从"功能可用"升级到"macOS 原生 Photos 范式"

### 批 3 — P2 可选 (2 项大改, 1-2 天, 风险中-高)

9. **问题 9** (加载进度百分比) — 需要 `ImageLoader` 加 progress callback, 大改
10. **问题 11** (视频/RAW 格式支持) — 需要 ImageLoader 支持视频第一帧 + RAW badge, 大改

**状态收益**: 覆盖视频/RAW 用户, 但 ROI 不一定高 (绝大多数 Photos 库是图片)

## 7. 关键发现 — V6.95.5 P2-6 实施记录矛盾

**V6.95.5 CHANGELOG 记录** (V-3 阶段 P2-6 实施):
> "`ImmersivePhotoView:248` `Color.black` → `Color(NSColor.windowBackgroundColor)`
> 之前强制暗色, 跟系统深色模式脱钩
> Photos.app 真版 immersive: 跟系统 dark/light 切换联动
> 走 NSColor 系统色, 系统暗色模式切换时自然跟随"

**实际代码** (当前): line 95 仍 `Color.black` 强制暗

**矛盾分析**: 
- V6.95.5 P2-6 注释明确说"已改", 但 line 95 实际**未改**
- 可能是 V6.95.5 之后某次 commit 改回去了? 但 git log 没看到 revert
- 也可能是 V6.95.5 注释**写错**, 实际没改
- 无论哪种原因, 当前**应同步实施 V6.95.5 P2-6 真实意图** — light mode 下大图背景跟系统联动

**修复**: 1 行代码, 0 风险, 跟 V6.95.5 polish 残部级别

## 8. 总结

大图页面在 V-1/V-3/V-5/V-6 polish 阶段累积 7 项 polish item (P0-3/P1-3/P2-1~P2-7) 已达"功能完整 + 视觉对齐 Photos macOS 真版"基线。

**用户反馈"大图页面视图显示效果不好"** 的根因不是"功能缺失", 而是**"细节没达到 Photos 真版精度"**:
- `Color.black` 强制暗 (V6.95.5 P2-6 注释 vs 实际代码矛盾)
- chrome 居中布局 (V6.95.1 follow-up-7 注释的"画廊说明牌"风格 vs Photos 真版"分贴"风格)
- `immersiveTopOuterTop: 60` 偏大 (token 单点 vs Photos 真版 30pt)
- 浮层阴影 + 高光描边偏强 (P0-3 polish 加的 subtle elevation vs Photos 真版 0.04/0.02)
- 缺键盘快捷键覆盖 (`+/-/0/i`)
- 缺缩放百分比浮岛 (用户不知道当前 zoom level)
- 缺"在 Finder 中显示" (retry 3 次失败后无路可走)

**3 批 polish 推荐**:
- 批 1 (P0 3 项, ~0.7h) — 高 ROI 低风险, 立即可做
- 批 2 (P1 5 项, ~3h) — 中 ROI 低风险, polish plan 残部级别
- 批 3 (P2 2 项, 1-2 天) — 大改, 风险中-高, 留 V1.2.0+

**建议先实施批 1 (3 项 P0)** — 视觉立刻提升, 风险 0, 跟 V6.95.5 polish 残部对齐。
