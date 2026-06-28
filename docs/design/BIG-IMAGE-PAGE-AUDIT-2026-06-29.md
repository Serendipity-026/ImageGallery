# 大图页面问题审计 (2026-06-29)

> **目的**: 用户反馈"大图页面显示效果不好", 系统性审计 2 个大图展示位置
> **范围**:
>   1. **DetailView.bigImageCard** (主窗口右列, V4.35.0 落地, V6.54 polish)
>   2. **ImmersivePhotoView** (全屏大图页, V6.95.34-36 polish)
> **触发**: 用户提供 appshot (主窗口 "全部" 666 张截图 + detail panel 元数据),
>   反馈大图页面 chrome 位置 + 大图本身显示效果

---

## 0. appshot 截图分析 (用户提供)

**截图内容**: 主窗口 "全部" 666 张 215.9MB
- 左侧 sidebar 6 段 (我的图馆 / 智能文件夹 / 我的文件夹 / 标签)
- 中央 grid 24+ 缩略图
- 顶 toolbar 完整 (缩略图大小 200px + 5 按钮 + 搜索栏)
- **appshot 中 selected 是 _7_Sunny_来自小红书网页版.jpg, 1431×1080, 562KB**

**截图实际显示的"大图"**: appshot 文字描述里大量文本(1080×1920, 839KB, 2026-06-28 标签, 点击+添加标签, 未评分) — 这是 **detail panel (DetailView) 右列**的元数据,**不是** ImmersivePhotoView 全屏大图页

**结论**: 用户的"大图页面"实际指 **DetailView.bigImageCard** (主窗口 detail panel 中的大图卡),而不是 ImmersivePhotoView 全屏页。下方按这个理解审计。

---

## 1. DetailView.bigImageCard 现状盘点 (主窗口右列大图)

| 元素 | 实现 | 视觉评估 |
|---|---|---|
| **大图区** | line 180-300, `GeometryReader { cardGeo in Image(nsImage:).resizable().aspectRatio(.fit).frame(maxWidth: cardGeo.size.width, maxHeight: cardGeo.size.height) }` | ✅ 自适应, 不溢出 |
| **加载中** | line 220-228, `RoundedRectangle.fill(Palette.cellFilled).modifier(Shimmer(duration: 1.2))` | ✅ 标准 shimmer |
| **加载失败** | line 200-218, icon + caption + Finder 按钮 | ✅ Photos 真版范式 |
| **底部翻页** | line 268-300, overlay `chevron.left` / `chevron.right` / 索引 1/N, `.ultraThinMaterial` | ✅ Quick Look 风格 |
| **大图高度** | line 105, `layoutPriority(1)` 让大图占 60% 可视高度 | ✅ Photos 风格 |
| **背景** | line 122, `.background(.bar)` | ✅ material 统一 |

**当前实现评分**: 8/10, 整体 Photos 真版范式对齐。

---

## 2. DetailView.bigImageCard 实际问题 (基于代码 + appshot 推断)

### 🟡 问题 1: 大图切换时 `transition(.opacity.combined(with: .scale(scale: 0.95)))` 抖动

**现状** (line 263-265):
```swift
.id(photo.id)
.transition(.opacity.combined(with: .scale(scale: 0.95)))
.animation(Animations.bouncy, value: photo.id)
```

**问题**:
- `Animations.bouncy` spring 动画 + 0.95 scale 起始, 大图切换时**先缩小再放大**
- **视觉抖动感** (用户切换图片感觉"抖"一下)
- Photos 真版 detail panel 切换是**纯 opacity 淡入淡出**, 不缩放

**Photos macOS 真版 (Sonoma+)**:
- 切换图片: 旧图 opacity 0 (0.2s 淡出) → 新图 opacity 1 (0.2s 淡入)
- 无 scale, 无 spring
- 视觉: 平滑淡入淡出, 不抖

**修复**:
- `.transition(.opacity)` 替代 `.combined(with: .scale(scale: 0.95))`
- `.animation(.easeInOut(duration: 0.2), value: photo.id)` 替代 `Animations.bouncy`

**ROI**: 🟢 **中-高** — 1 行改动, 立即提升切换流畅感
**风险**: 0 (改 transition modifier)

### 🟡 问题 2: 翻页按钮 `disabled` 态 opacity 0.3 但 chevron 仍可点

**现状** (line 277-279, 295-297):
```swift
.disabled(!canPrev)
.opacity(canPrev ? 0.9 : 0.3)
```

**问题**:
- opacity 0.3 太"亮" — Photos 真版 disabled 是 opacity 0.2 (更弱化)
- 0.3 让 disabled 按钮看着"还能点"

**修复**:
- `opacity(canPrev ? 0.9 : 0.2)` 
- 0.1 行改动, 0 风险

**ROI**: 🟢 **低**

### 🟡 问题 3: 翻页索引 "5/24" 居中,但 chevron 贴边 — chevron 容易点错

**现状** (line 270-300):
- 左 chevron + Spacer + 索引 (居中) + Spacer + 右 chevron
- chevron 用 `frame(width: 26, height: 26)` 小尺寸
- 但 detail panel 实际宽度 280-480pt, chevron 间距大

**问题**:
- chevron **不在大图边缘** — 在大图**底部居中区域**的两端
- 跟大图视觉不连接 — 用户看到"底部有两个按钮", 不知道是翻页
- Photos 真版 chevron 在大图**左右边缘** (跟大图视觉对齐)

**修复**:
- chevron 改用 `.overlay(alignment: .leading) { ... }` + `.overlay(alignment: .trailing) { ... }`
- 大图**左右边缘各 8pt** 处放 chevron
- 索引保持底部居中

**ROI**: 🟢 **中** — 8 行改动, 视觉更 Photos 真版
**风险**: 低 (overlay 改 alignment, 不改结构)

### 🟡 问题 4: 大图垂直对齐 — 默认居中, 视觉"漂"在 panel 中央

**现状** (line 188-200):
```swift
GeometryReader { cardGeo in
    Image(nsImage: nsImage)
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(maxWidth: cardGeo.size.width, maxHeight: cardGeo.size.height)
}
```

**问题**:
- 大图 `aspectRatio(.fit)` + `frame(maxWidth, maxHeight)` 在 GeometryReader 内**默认居中**
- 横向图 (1431x1080) 在 detail panel 360pt 宽时 → 高度 271pt,**视觉在大图区上下居中**, 上方留白多
- 竖向图 (1080x1920) → 高度 640pt **超出 60% 可视高度**, 实际溢出

**修复**:
- 加 `.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)` 让大图在可视区内**居中**
- 实际行为不变, 但显式声明 alignment

**ROI**: 🟢 **低** — 1 行改动
**风险**: 0

### 🟡 问题 5: 大图加载 placeholder (Shimmer) 高度 0 — 看起来"挤在顶端"

**现状** (line 224-228):
```swift
RoundedRectangle(cornerRadius: Radius.md)
    .fill(Palette.cellFilled)
    .frame(maxWidth: .infinity)
    .modifier(Shimmer(duration: 1.2))
```

**问题**:
- Shimmer 只 `frame(maxWidth: .infinity)`, **高度由 GeometryReader 决定** (60% 可视)
- 但 Shimmer 在 GeometryReader 外面 (line 230 `}` 才闭合 GeometryReader)... 等等, 让我看

实际: line 182 `Group {` → line 232 `}` (Group 闭), Shimmer 跟 Image 同在 Group 内,**两者都受 GeometryReader 约束**。所以 Shimmer 高度 = 60% 可视高度。**OK 这个是 OK 的**。

### 🟡 问题 6: 大图加载 shimmer 没有"圆角"渐变 — 视觉生硬

**现状**:
- `RoundedRectangle.fill(Palette.cellFilled).modifier(Shimmer(duration: 1.2))`
- Shimmer modifier 加在 fill **之后**?

让我看 Shimmer modifier 实现,确认 fill 跟 Shimmer 顺序:

实际: `RoundedRectangle.fill(...).frame(...).modifier(Shimmer(...))` — Shimmer 在 frame 之后,作用在**整个 RoundedRectangle frame** 上,Shimmer 应该是 gradient overlay, 不影响 fill。

**问题**:
- Shimmer 是 gradient 动画, RoundedRectangle fill 是单色 — 两者叠加效果 OK
- 但 Shimmer duration 1.2s 偏长 (Photos 真版 0.8-1.0s), 视觉"慢"

**修复**:
- Shimmer duration: 1.2s → 0.9s
- 0 风险

**ROI**: 🟢 **低**

### 🟡 问题 7: 大图右侧 detail panel 紧贴主 grid — 无"分隔间距"

**现状** (line 100-123):
- DetailView 是 VStack(alignment: .leading, spacing: 0) {
- 1️⃣ bigImageCard  0 padding 紧贴左边缘
- VStack 内部 spacing.lg
- }
- .background(.bar)
- .frame(minWidth: 280, idealWidth: 340, maxWidth: 480)

**问题**:
- bigImageCard **左边缘 0 padding** + `.bar` material 背景 → 大图贴 detail panel **左边缘**
- Photos 真版 detail panel 大图**左右 8-12pt padding** (留 material 边缘呼吸)

**修复**:
- bigImageCard 加 `.padding(.horizontal, Spacing.sm)` (8pt) 或 `Spacing.md` (12pt)
- 5 行改动
- 0 风险

**ROI**: 🟢 **中-高** — 立即提升大图"呼吸感"

### 🟡 问题 8: 大图加 pinch / 双击 zoom 缺失 — Photos 真版支持

**现状**:
- bigImageCard 只显示大图, 无缩放手势
- ImmersivePhotoView 有缩放 (V6.95.35 P1-3 加了 +/=/-/0 快捷键)
- 但 detail panel 大图**完全没有缩放** — 用户想看细节只能进 ImmersivePhotoView

**Photos macOS 真版**:
- detail panel 大图**支持双击全屏** (→ 跟 ImmersivePhotoView 一样)
- 鼠标滚轮 / pinch → 大图放大

**修复**:
- detail panel 大图加 `MagnificationGesture` 缩放 (1x - 8x)
- 双击触发跟 ImmersivePhotoView 同样的 fit ↔ 2x 切换
- 复杂, 1-2 小时, 中风险

**ROI**: 🟡 **中-高** — 提升 detail panel 大图实用性
**风险**: 中 (跟 ImmersivePhotoView zoom state 协调, 切换 photo 重置 zoom)

### 🟢 问题 9: detail panel 大图缺"占位比例"提示 — 大图加载中时无尺寸信息

**现状**:
- Shimmer 加载中, 用户**不知道这张图多大**
- 加载完才显示 1080x1920 信息 (line 339, infoCard)

**修复**:
- Shimmer 时也显示 photo.width × photo.height (从 model 拿, 不需加载)
- 1 行, 0 风险

**ROI**: 🟢 **低**

### 🟢 问题 10: 大图无 `.contextMenu` "在 Finder 中显示" 选项

**现状** (line 140-152):
- DetailView contextMenu 只有"复制"
- 没有"在 Finder 中显示" — 用户要手动去 operationsCard 之外操作

**修复**:
- contextMenu 加 "在 Finder 中显示" button (NSWorkspace.activateFileViewerSelecting)
- 3 行, 0 风险

**ROI**: 🟢 **中**

---

## 3. 实施路线 (按 ROI + 风险)

### V1.0.0 前 (低风险 + 立即价值, 1-1.5 小时, 6 commit)

| # | 主题 | 工作量 | 改动 | ROI |
|---|---|---|---|---|
| 1 | 大图切换 transition 改纯 opacity (去 scale + bouncy) | 0.1h | line 264-265 | 🟢 中-高 |
| 2 | disabled 态 opacity 0.3 → 0.2 | 0.05h | line 278, 296 | 🟢 低 |
| 3 | chevron 改 .overlay alignment (大图左右边缘) | 0.5h | line 268-300 重写 | 🟢 中 |
| 4 | 大图加左右 padding 8-12pt (呼吸感) | 0.1h | line 180 + Spacing | 🟢 中-高 |
| 5 | Shimmer duration 1.2s → 0.9s | 0.1h | line 227 | 🟢 低 |
| 6 | Shimmer 加载时显示 width × height | 0.2h | line 224-228 | 🟢 低 |

**总: 1.05 小时, 6 commit, +20/-10, 0 风险**

### V1.1+ (中风险, 3-4 小时, 2 commit)

| # | 主题 | 工作量 | 风险 |
|---|---|---|---|
| 7 | 大图加 MagnificationGesture 缩放 + 双击 fit/2x | 2h | 中 |
| 8 | contextMenu 加 "在 Finder 中显示" | 0.1h | 0 |

### V1.2+ (探索性)

| # | 主题 | 工作量 | 风险 |
|---|---|---|---|
| 9 | 大图加载时显示 EXIF 关键信息 (拍摄日期/相机) | 1h | 低 |
| 10 | 大图 LazyVStack 替代 GeometryReader (性能) | 2h | 中 |

---

## 4. 跟 ImmersivePhotoView (全屏大图页) 关系

| 项目 | DetailView.bigImageCard | ImmersivePhotoView |
|---|---|---|
| 触发方式 | 主窗口选中缩略图 (右列自动显示) | 双击 / 回车 / Enter 全屏 |
| 大小 | 60% 可视高度 (受 detail panel 宽度约束) | 全屏覆盖 (GeometryReader 全屏) |
| 缩放 | ❌ 无 (V1.1+ 加) | ✅ 1x-8x, +/-/0 快捷键 + 双击 fit/2x |
| 翻页 | ← / → 底部居中 | ← / → 快捷键 + edge hover chevron |
| 关闭 | 点击别处 (取消选中) | Esc / 顶 chrome X / ⌘W (待加) |
| 浮层 (info) | 永远在下方 (同 panel) | i 键 toggle 浮层 (P0-1 待加) |
| chrome 自动隐藏 | ❌ 永久显示 | ✅ 0.5s 淡出 |

**结论**: DetailView.bigImageCard 是 "**主窗口内的快速预览**", ImmersivePhotoView 是 "**沉浸式全屏大图**" — 2 个场景分开打磨, 但共享一些 polish 思路 (transition / opacity / Shimmer)。

**V1.0.0 前 6 项** 主要是 DetailView.bigImageCard 的快速打磨, 跟 ImmersivePhotoView 之前 V6.95.34-36 (批 1-3) 11 项 互补, 互不冲突。
