# 大图页面 (ImmersivePhotoView) post-audit 打磨建议 (2026-06-29)

> **目的**: audit 报告 11 项 (5 visual + 3 interaction + 3 state coverage) 100% 落地后 (批 1-3 V6.95.34-36),
> 继续扫描 audit 之外的真低风险打磨点 — 8 项 post-audit 候选
> **范围**: `ImageGallery/Views/ImmersivePhotoView.swift` (810 行)
> **基线**: V6.95.34/35/36 (批 1-3 polish) + V6.95.40 (C.2 大图内存) + V6.95.1 part 6 (4 浮层) + V6.95.4/5/8/11/31 多轮
> **方法**: audit 11 项外的 4 类盲区扫描 — Photos 真版细节 / 边缘 case / 交互细节 / a11y 覆盖

---

## post-audit 8 项候选 (按 Photos 真版差距 + ROI 排序)

### 🔴 P0-1: 浮层 (DetailView) 缺**关闭按钮** (i 键已有,但无视觉按钮)

**现状**:
- `i` 键 toggle 详情浮层 (V6.95.35 批 2 P1-4) — 键盘用户可关
- 但**没有视觉按钮** — 鼠标用户首次进入大图页, 不知道浮层可关, 永远 1/3 屏幕被挡
- 顶 chrome 只有文件名 + 关闭按钮(关大图页) + 缩放百分比
- 缺一个 "i" icon 按钮 toggle 详情浮层

**Photos macOS 真版 (Sonoma+)**:
- 顶 chrome 右侧有 `info.circle` 按钮, 跟 i 键联动
- hover 时高亮, 点击 toggle 浮层, 按钮自身也高亮表达 "on/off" 状态

**修复 ROI**: 🟢 **高** — 1 个 Button + 1 个 .help(Copy.immersiveToggleInspector) (新增 i18n key)
- 风险 0 (加法, 不改现有逻辑)
- 1 小时, 30 行内
- 立刻提升"鼠标用户体验"跟 Photos 真版对齐

### 🟡 P0-2: 翻图 chevron (`isHoveringLeft/Right` → 边缘按钮) **缺键盘 focus 视觉**

**现状** (line 110-130):
- `isHoveringLeft/Right` 状态由 Color.clear hit testing 触发
- 鼠标 hover 边缘时按钮 fade in
- 但**键盘翻页 (`←` / `→`) 时没有视觉指示** — 用户按了键, 大图切换, 但没看到 "刚才我按了哪"

**Photos macOS 真版 (Sonoma+)**:
- 键盘翻页时, chrome 浮岛**重新淡入 0.5s** (跟鼠标 hover 一致)
- 让用户知道"我刚按了键, 翻图了"
- 当前实现: 键盘翻页不动 chrome, 容易让用户疑惑"我按了没"

**修复 ROI**: 🟢 **中-高** — `goPrev/goNext` 加 `scheduleChromeAutoHide()` 即可 (复用现有函数)
- 风险 0
- 0.5 小时, 4 行

### 🟡 P0-3: 翻页 chevron `disabled` 态视觉一致 — 当前无 disabled 视觉

**现状** (line 640-680):
- 顶 chrome 关闭 / 缩放按钮 + 底 chrome 上/下张按钮 + 边缘按钮都用 `ChromeIconButtonStyle()`
- 都没处理 disabled 态视觉 (Photos 真版 disabled 时 0.3 opacity)
- 用户翻到第一张, 点 "上张" 没反应 (`.disabled(!canPrev)`), 但视觉上看不出"这是 disabled 按钮"

**修复 ROI**: 🟢 **中** — 改 `ChromeIconButtonStyle.swift`, 加 `disabledOpacity` (0.3 跟 Photos 一致)
- 1 文件 5 行
- 风险 0 (modifier 加法, 不破坏现有)

### 🟡 P1-1: 缩放百分比浮岛 (topChrome `100%`) **缺 fit/2x 智能 step**

**现状** (V6.95.35 批 2 P1-5):
- 缩放 100% / 125% / 156% / 195% ... 1.25x step, 用户看到一串不圆整数
- "Fit" (100%) 跟 "100%" 视觉上一样, 不知道当前是 fit 还是 100% 整数倍

**Photos macOS 真版 (Sonoma+)**:
- 双击大图 = fit ↔ 2x (固定 step)
- 拖动 / pinch = 自由 step, 但 100% / 150% / 200% / 300% / 400% 是 round 整数
- 显示 "100%" (fit 状态) / "200%" (2x) / "Fit" 三种文字

**修复 ROI**: 🟡 **中** — 缩放百分比格式化
- `Int(zoomScale * 100) == 100` 时显示 "Fit"
- 其他时显示整数百分比 + .monospacedDigit
- 5 行, 0 风险

### 🟡 P1-2: 全屏双击大图 → 退出大图页 (Photos 真版)

**现状**:
- 单击大图 → 切 chrome (toggle 显示/隐藏)
- 双击大图 → fit ↔ 2x 切换
- **没有"双击退出"** — macOS Sonoma+ Photos 真版行为: 双击 (在非 zoom 状态) 退出大图页

**Photos macOS 真版 (Sonoma+)**:
- fit 状态双击 → 2x zoom
- 2x 状态双击 → fit
- **Esc 退出** (当前已有)
- 但**没有"双击退出"** — 这个是 macOS Preview 行为, 不是 Photos 行为
- **修正**: Photos 真版无"双击退出"行为, **应跳过此建议**

**修复 ROI**: 🟢 跳过 — 不是 Photos 真版行为, 是误判

### 🟢 P1-3: DetailView 浮层 (右列) 缺**可拖拽调整宽度**

**现状** (line 145-180):
- 浮层宽度由 `computeOverlayWidth` 响应式计算 (≥1400 360pt / ≥1000 280pt)
- **不可拖拽** — 用户无法手动调宽度

**Photos macOS 真版 (Sonoma+)**:
- 浮层左边缘有 **drag handle** (3pt 宽, 透明), 拖动调整宽度
- 最小 240pt, 最大 480pt, 实时响应
- 关闭后宽度恢复

**修复 ROI**: 🟡 **中** — 加 1 个 drag handle + 1 个 `@State inspectorWidth` + drag gesture
- 风险低 (drag gesture 沙盒可验证)
- 1-2 小时, 30 行
- 提升"power user 体验" 跟 Photos 真版对齐

### 🟢 P1-4: 加载失败 "在 Finder 中显示" 按钮 (V6.95.35 P1-6) **文件名也加 clickable**

**现状** (line 430-450):
- 失败 view: ⚠️ + "加载失败" + 文件名 (Text 不可点) + retry + Finder 按钮
- 文件名**不可点击**, 用户必须用 Finder 按钮

**Photos macOS 真版 (Sonoma+)**:
- 文件名**本身就是按钮** — 直接 click 触发在 Finder 中显示
- 节省 1 个按钮, 视觉更干净

**修复 ROI**: 🟢 **低-中** — 文件名加 `.onTapGesture { NSWorkspace.shared.activateFileViewerSelecting(...) }`
- 5 行, 风险 0
- 但 ROI 不高 (已有 Finder 按钮)

### 🟢 P1-5: 顶 chrome 缺**favorite / rating 快捷键** (`f` / `1`-`5`)

**现状** (line 240-265):
- 快捷键: ← → Esc Space +/-/0 i (10 个)
- **没有 favorite (`f`) / rating (`1`-`5`)** — Photos 真版大图页核心快捷键

**Photos macOS 真版 (Sonoma+)**:
- `f` toggle favorite
- `1`-`5` 评分 (1-5 星)
- `i` toggle inspector
- 跟 toolbar / context menu 联动

**修复 ROI**: 🟡 **中** — 加 6 个 onKeyPress, 调 `photo.isFavorite.toggle()` + `photo.rating = N`
- 需要 ModelContext — 当前 struct 没注入, 需加 `@Environment(\.modelContext)` + 1 个 helper
- 1-2 小时, 30 行
- 风险低 (纯加法, 不改现有)

### 🟢 P2-1: 顶 chrome "i" toggle 按钮缺**状态视觉** (on/off 表达)

**现状** (P0-1 提议的"i"按钮):
- 点击 toggle `isInspectorHidden`
- 按钮自身**不表达 on/off** — 跟 Photos 真版 "高亮 = on" 不一致

**Photos macOS 真版 (Sonoma+)**:
- `info.circle` 按钮: 关 → `info.circle`, 开 → `info.circle.fill` (实心)
- 浮层在时按钮高亮, 浮层不在时按钮 normal

**修复 ROI**: 🟢 **低** — 跟 P0-1 一起做
- `isInspectorHidden ? "info.circle" : "info.circle.fill"`
- `.foregroundStyle(isInspectorHidden ? Color.white.opacity(0.5) : .white)`
- 5 行, 风险 0

### 🟢 P2-2: 缩放时 chrome 不自动隐藏 (当前是 idle 0.5s 统一)

**现状** (line 280-285):
- `scheduleChromeAutoHide()` 是全局 timer — chrome 一直显示, idle 0.5s 后淡出
- 用户缩放大图, chrome 还在, **遮挡缩放视野** (用户期望: 缩放时 chrome 隐藏, 看完缩放比例再显示)

**Photos macOS 真版 (Sonoma+)**:
- 缩放 (手势 / 快捷键) 期间 chrome 立即淡出
- 缩放结束 (MagnificationGesture onEnded) 后 chrome 0.5s 内淡入
- 让缩放操作"不被 chrome 干扰"

**修复 ROI**: 🟢 **中** — `MagnificationGesture onChanged` 加 `chromeHideTask?.cancel(); isChromeVisible = false`
- `onEnded` 调 `scheduleChromeAutoHide()` (chrome 0.5s 内淡入)
- 5 行, 风险 0

### 🟢 P2-3: 大图加载时 chrome 显示状态不一致

**现状**:
- `loadedImage` nil → spinner + 文件名 (但 chrome 也显示 topChrome 文件名 — 重复)
- `loadedImage` 加载完 → chrome 立即显示 (没淡入动画)

**Photos macOS 真版 (Sonoma+)**:
- 加载中 chrome 隐藏 (只显示 spinner, 满屏沉浸)
- 加载完 chrome 0.3s 淡入

**修复 ROI**: 🟢 **中** — 加载中 `isChromeVisible = false`, 加载完 `scheduleChromeAutoHide()`
- 但要小心 race condition: 加载期间用户按 Esc 想退出
- 10 行, 风险 中 (要测 race)

### 🟢 P2-4: 顶 chrome 关闭按钮缺 **⌘W 提示** (`.keyboardShortcut`)

**现状** (line 565-580):
- 关闭按钮: `Button { onDismiss() } label: { xmark }`
- **没快捷键提示** — 用户不知道 ⌘W 可关

**Photos macOS 真版 (Sonoma+)**:
- 关闭按钮 `.keyboardShortcut("w", modifiers: .command)` — 鼠标用户 hover 看到 ⌘W
- 当前已有 `.onKeyPress(.escape)`, 加 ⌘W 是补充

**修复 ROI**: 🟢 **低** — 加 `.keyboardShortcut("w", modifiers: .command)`
- 但要小心: `⌘W` 在 macOS 默认是关 window, 跟大图页 onDismiss 行为一致, 应该是增强
- 2 行, 风险 0

### 🟢 P2-5: 大图 zoom 浮岛 (topChrome `100%`) 文字**缺 a11y label**

**现状** (line 545-555):
- `Text("\(Int(zoomScale * 100))%")` — 视觉百分比
- **没有 `.accessibilityLabel`** — VoiceOver 念 "100 percent" (SwiftUI 默认), 但 Photos 真版念 "缩放比例 100%, 双击重置"

**Photos macOS 真版 (Sonoma+)**:
- VoiceOver 念 "缩放 100%, 双击重置为适应窗口"
- 缩放按钮是 `accessibilityAddTraits(.isButton)`

**修复 ROI**: 🟢 **中** — 加 `.accessibilityLabel("缩放 \(zoom%)%")` + `.accessibilityHint("双击重置")`
- 5 行, 风险 0

### 🟢 P2-6: 大图页面**无 `.focusEffectDisabled(false)` + focus ring** (keyboard nav)

**现状** (line 240):
- `.focusable()` — 整体可 focus
- 但**无 focus ring** — 键盘用户 (Tab) 不知道 focus 在哪

**Photos macOS 真版 (Sonoma+)**:
- 全 view 有 focus ring (subtle 蓝色 outline)
- 1 个元素被 focus 时, 其他 chrome 淡到 0.5 opacity

**修复 ROI**: 🟡 **中-高** — 加 `.focusEffectDisabled(false)` + 1 个 `@FocusState`
- 复杂, 2-3 小时
- 风险 中 (focus ring 跟现有 chrome 浮岛可能冲突)

### 🟢 P2-7: 加载失败重试 `loadFailed = false` 后没立即清空 `loadedImage`

**现状** (line 502-510):
- 重试按钮: `loadFailed = false`
- `.task(id: currentPhoto?.id)` 自动重跑
- 但 `.task` 检测 `currentPhoto?.id` 没变 — **可能不重跑**
- V6.95.40 加了 `loadedImage = nil` 在 onChange, 但 retry 不触发 onChange

**修复 ROI**: 🟡 **高** — retry 按钮加 `loadedImage = nil; loadProgress = 0`
- 风险 0 (纯加法)
- 1 行
- 防止 retry 时旧 loadedImage 残留视觉

---

## 实施路线 (按 ROI + 风险)

### V1.0.0 前 (低风险 + 立即价值, 1.5-2 小时, 5 commit)

| # | 主题 | 工作量 | 风险 | 改动 |
|---|---|---|---|---|
| **P0-1** | 浮层 i 按钮 + on/off 视觉 | 1h | 0 | +30 行 + 1 Copy key |
| **P0-2** | 键盘翻图 chrome 重置 | 0.5h | 0 | +4 行 goPrev/goNext |
| **P0-3** | disabled 态 0.3 opacity | 0.5h | 0 | +5 行 ChromeIconButtonStyle |
| **P1-1** | zoom Fit/整数 智能 step | 0.5h | 0 | +5 行 topChrome |
| **P2-1** | i 按钮 on/off 视觉 | 0h | 0 | 跟 P0-1 一起做 |

**V1.0.0 前 commit**: 5 项 polish, 1 提交 / 1 改 = 5 commit, 总 +50 行
**收益**: 大图页"鼠标用户 + 键盘用户 + a11y 用户"三向体验对齐 Photos 真版

### V1.1+ (中等风险, 4-6 小时, 4 commit)

| # | 主题 | 工作量 | 风险 | 改动 |
|---|---|---|---|---|
| **P1-3** | 浮层拖拽调宽度 | 2h | 低 | +30 行 drag handle |
| **P1-5** | favorite/rating 快捷键 | 2h | 中 | +30 行 onKeyPress + ModelContext |
| **P2-2** | 缩放时 chrome 自动隐藏 | 0.5h | 0 | +5 行 MagnificationGesture |
| **P2-7** | retry 立即清空 loadedImage | 0h | 0 | +1 行 retry button |

### V1.2+ (高风险 / 探索性, 6+ 小时, 3 commit)

| # | 主题 | 工作量 | 风险 | 改动 |
|---|---|---|---|---|
| **P1-4** | 失败文件名 clickable | 0.5h | 0 | +5 行 .onTapGesture |
| **P2-3** | 加载时 chrome 隐藏 | 1h | 中 | +10 行 + race test |
| **P2-4** | ⌘W 关大图页 | 0.5h | 低 | +2 行 .keyboardShortcut |
| **P2-5** | zoom 浮岛 a11y | 0.5h | 0 | +5 行 .accessibilityLabel |
| **P2-6** | 全 view focus ring | 3h | 中 | +50 行 @FocusState |

### 跳过

- **P1-2 "双击退出大图"** — 不是 Photos 真版行为 (macOS Preview 才是), 误判, 跳过

---

## 推荐执行

**V1.0.0 前 (本沙盒可做)**: P0-1 + P0-2 + P0-3 + P1-1 + P2-1 = **5 项 1.5-2 小时**
**建议**: 用户确认后, 一次性 patch 5 项, 1 个 polish commit + 1 个 build 验证报告
