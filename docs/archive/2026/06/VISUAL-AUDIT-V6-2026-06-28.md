# ImageGallery 视觉审计 V6 (2026-06-28) — 详情区 / 设置区 / Popover / Sheet / Empty / Toast

> **范围**: 详情区 (DetailPane/MultiSelectDetailView/DuplicatesDetailView/TrashDetailView) + 设置区 (SettingsView) + Popover (FilterUnified/OptionList) + Sheet (BatchRename/SmartFolder/Markup/KeyboardShortcuts) + EmptyState (EmptyStateView/PhotoGridEmptyState) + Toast (ToastView) + 键盘 (ContentKeyboardShortcuts) — V-4/V-5 之外的全部 UI 区域
> **基线**: V-5 (P0/P1/P2 全部完成, V6.95.18) + V6.95.16.11-14 用户反馈 hotfix 后的当前实现
> **方法**: 21 个 view 文件 5958 行全量扫描 + Photos.app 真版视觉对照 + 14 项 ROI 排序优化建议
> **目标**: 把"次要区域"也拉到 Photos 真版品质, 避免 V-4/V-5 主区域打磨后其他区域成为"短板"

---

## A. 现状摘要 (按区域)

### A.1 详情区 (DetailPane 248 + DetailView 769 + MultiSelect 194 + Duplicates 87 + Trash 143 = 1441 LOC)

**当前实现**:
- **DetailPane**: 5 态机 (storage-error / trash / duplicates / multi / empty), V6.95.1 B 改造后单图已迁入 ImmersivePhotoView 右侧
- **DetailView**: V3.5.21 卡片化 → V4.24 Photos 风格 → V6.95.1 hideBigImage API 备 Immersive 嵌入
- **MultiSelectDetailView**: 5 batch action (移动/标签/评分/导出/删除) + 取消, V4.4.7 按钮 Label 左对齐 + .controlSize(.large)
- **DuplicatesDetailView**: 3 行 — 状态 + 单一操作 (保留最新) + 回收站 retentionDays 透传
- **TrashDetailView**: count == 0 走 EmptyStateView, 否则 3 区 (恢复/永久删除/清空) + V3.6.6 help tooltip
- **DetailPane 切换 transition**: V6.64.4 scale 0.96 渐变 (.asymmetric insertion/removal)

**V-1~V-5 已完成**:
- ✅ 5 态机 + .id(viewKind) 触发 transition
- ✅ V6.64.4 asymmetric transition (insertion 0.96 / removal 1.02)
- ✅ 按钮 Label 左对齐 + .controlSize(.large)
- ✅ V6.95.1 hideBigImage 拆分主窗口 / immersive 双用法
- ✅ EmptyStateView V6.61 视觉重做 (style enum + 圆形 backdrop)
- ✅ TrashDetailView V4.9.0 走 EmptyStateView count==0 分支

**待优化** (按 ROI 排序):
- ❌ **DetailPane 空态** (EmptyDetailPlaceholder) 仅"photo icon + selectAPhoto + hint"3 行, 无 backdrop 圆形, 跟 V6.61 EmptyStateView 范式脱节
- ❌ **DetailPane storage-error** 用 EmptyStateView(.destructive) 但 ⚠️ icon 是 `exclamationmark.triangle` (跟 .warning 撞) — 视觉分层弱
- ❌ **DuplicatesDetailView** "保留每组最新" 按钮无 destructive 视觉锤 — 但操作不可逆 (Photos 真版 duplicate 操作用 .bordered + 红色 tint)
- ❌ **DetailView 操作区** operationsCard 3 按钮 (favorite/Finder/删除) — favorite 按钮 V5.7 已删 ❤ 但 DetailView 没同步删, dead code
- ❌ **TrashDetailView 状态区 icon** 用 `trash` SF Symbol, 但 EmptyStateView 走 EmptyStateView(.neutral) 范式, 状态区 (有照片时) 没用 .hierarchical + 圆形 backdrop, 跟 V6.61 范式分裂
- ❌ **DetailView 4 card 视觉** 改 V4.24 后靠 Spacing.lg 分隔, 但 operationsCard / infoCard 内部字号无明显分层 (caption / body / subhead 混用)

### A.2 设置区 (SettingsView 352 + Panels 542 + Components 260 = 1154 LOC)

**当前实现**:
- 5 categories (general / appearance / library / language / about), V6.39.0 7→5 合并 (回收站并入 library, 快捷键并入 general)
- V6.86.4 icon 全 outline (替代 .fill), 跟 macOS Sonoma+ System Settings 一致
- V6.92.4 titleSubtitleGap Spacing.sm → Spacing.xs (4pt, 跟 System Settings 紧凑)
- V6.45 持久化最后选中 category
- V6.64.2 真实 GitHub URL (替代 placeholder)

**V-1~V-5 已完成**:
- ✅ 5 categories 平衡密度 (V6.39.0 / V6.90.0)
- ✅ outline icon 全 token 化 (V6.86.4)
- ✅ titleSubtitleGap 紧凑 (V6.92.4)
- ✅ 7 UserSettings 字段覆盖 (defaultImportLocation / doubleClickAction 等)

**待优化**:
- ❌ **SettingsView 顶栏** 无 search field — System Settings 14+ 有顶部搜索框, 用户大设置库时找不到 (但我们 5 categories 暂不需要)
- ❌ **SettingsView+Panels 5 panel 间 padding 32pt** — System Settings 实际 24pt, 32pt 偏松
- ❌ **SettingsView+Components 内 toggle/slider 控件** 无 keyboard 焦点环 (system 默认有, 但 一些自定义 row 缺)
- ❌ **About panel version 显示** 单行, 用户看 changelog 需手动打开 GitHub — System Settings 实际 "Version X.X.X (Build Y) · Realease Notes" 可点击
- ❌ **Library panel** "导入 / 导出默认" 段落无 preview (用户不知效果), 跟 BatchRenameSheet live preview 范式分裂
- ❌ **Appearance panel** 强调色 12 选 Grid 当前无 hover preview (Photos 真版强调色 hover 即时预览)

### A.3 Popover 区 (FilterUnified 490 + OptionList 245 + PopoverItemFactory 245 + CategoryRow 345 + RatingRow 155 + FilterPopoverCoordinator 121 + PopoverChrome 45 + FilterPanelView 136 = 1780 LOC)

**当前实现**:
- **FilterUnifiedPopoverController**: V5.63-1 单 popover 4 可折叠 sections (folder/tag/shape/rating), accordion 模式
- **OptionListPopoverController**: V5.77 通用 popover (T: OptionListItem), 3 row + chevron + ✓ 视觉锤
- **PopoverItemFactory**: V4.81.0 抽 6 个 factory method 供 4 子 popover 共用
- **CategoryRowView**: V4.83.0 顶层 row, V5.9 三态视觉锤 (default / hover / active)
- **RatingRowView**: V5.5 5 颗星 + 文字, 26pt 固定高
- **FilterPopoverCoordinator**: V5.63-1 单 popover lifecycle
- **PopoverChrome**: V4.80.0 NSVisualEffectView.popoverHost() 范式 helper
- **FilterPanelView**: V6.62 SwiftUI 替代 AppKit NSPopover 备选

**V-1~V-5 已完成**:
- ✅ V5.63-1 单 popover 替代 2 级 popover
- ✅ V5.77 通用 popover (3 行 V5.72/74/75 合并)
- ✅ V5.9 三态视觉锤 (default/hover/active)
- ✅ V4.81.0 factory 抽 6 方法
- ✅ V4.80.0 transl helper 抽 2 处复制

**待优化**:
- ❌ **CategoryRowView chevron 旋转** V5.63-2 用 NSAnimationContext 0.18s, 但没匹配 Animations.standard token (0.2s spring) — 时间感不齐
- ❌ **FilterUnifiedPopoverController section 展开/折叠** 0.18s easeInOut 缺 spring (Animations.standard 是 .interactiveSpring) — 跟全局动效调性脱节
- ❌ **OptionListPopoverController row 高度 24pt** — Photos 真版 popover row 28-30pt (更大点击 target)
- ❌ **RatingRowView 5 颗星** 14pt × 14pt, 偏小 — Photos 真版 16-18pt
- ❌ **PopoverChrome cornerRadius 12pt** — macOS Sonoma+ popover 实际 10pt (更紧凑)
- ❌ **FilterUnifiedPopoverController sectionContentPadding 12pt** — 跟 outerPadding 12pt 同值, 视觉边界不清 (V6.23 删 token 改 hardcode 留下了小冗余)
- ❌ **PopoverItemFactory.makeCheckItem** 用 NSButton(.switch) — macOS 14+ 推荐用 SwiftUI `Toggle`, 但 AppKit popover 仍要 NSButton, 当前选择 OK
- ❌ **FilterPanelView (SwiftUI 替代) 跟 FilterUnifiedPopoverController (AppKit) 并存** — 决策混乱, FilterPanelView 是 V6.62 NEW 试水但实际未在 toolbar 使用, dead code 风险

### A.4 Sheet 区 (BatchRename 176 + SmartFolder 164 + Markup 286 + KeyboardShortcuts 142 = 768 LOC)

**当前实现**:
- **BatchRenameSheet**: template 输入 + live preview 前 3 张 + within-batch collision 警告
- **SmartFolderCreateSheet**: 4 维 filter 摘要 + 13 SF Symbol 5 列选择 + accent icon preview
- **MarkupSheet**: NSView 自绘 PencilKit 替代 (V6.94.1 V-4 P0 #3)
- **KeyboardShortcutsSheet**: 6 类 23 快捷键 + kbd style monospace Text 模拟

**V-1~V-5 已完成**:
- ✅ BatchRenameSheet live preview 实时渲染
- ✅ BatchRenameSheet within-batch collision 警告
- ✅ SmartFolderCreateSheet V6.95.5.4 hotfix colorScheme 注入
- ✅ MarkupSheet V6.95.0 eraser compositingOperation = .clear 真擦除
- ✅ KeyboardShortcutsSheet 6 类分组 (file/edit/view/sidebar/sort/navigation)
- ✅ KeyboardShortcutsSheet kbd style monospace Text + .quaternary 背景

**待优化**:
- ❌ **BatchRenameSheet "Apply" 按钮** 无 destructive 视觉锤 — 但操作可逆 (⌘Z), Photos 真版 destructive 但可 undo 用 .borderedProminent (✓ OK)
- ❌ **BatchRenameSheet preview 区** 缩到 3 张 + "等 N 个", 但无缩略图 — Photos 真版 preview 缩略图缩略 (live preview 阶段 IO 太多, 当前不显示 OK)
- ❌ **SmartFolderCreateSheet icon Grid 5 列 13 图标** 单选 — Photos 真版 single-select 无 confirm 按钮直接关, 当前需要点 [Create] 按钮 (多一步)
- ❌ **MarkupSheet 工具栏** pen / marker / eraser + 颜色选择, 但无粗细 slider — Photos 真版 Markup 有粗细 (3-4 档)
- ❌ **MarkupSheet 撤销/重做** undoLastStroke in-sheet local, 但无 redo — 跟全局 ⌘Z ImageGalleryUndoManager 关系不明
- ❌ **KeyboardShortcutsSheet kbd style** 用 monospace Text + .quaternary 背景 + 圆角 — 但 macOS Sonoma+ 真 System Settings 用 RoundedRectangle 描边 + 浅灰, 视觉更"芯片化"
- ❌ **KeyboardShortcutsSheet 6 section 间 Divider** — Photos 真版无 Divider, 靠 Spacing.lg 分组

### A.5 EmptyState 区 (EmptyStateView 276 + PhotoGridEmptyState 164 + PhotoGridLoadingState 31 = 471 LOC)

**当前实现**:
- **EmptyStateView**: V6.61 视觉重做, 4 style (accent/neutral/warning/destructive) + 圆形 backdrop 120pt + 56pt hierarchical icon
- **PhotoGridEmptyState**: 6 场景切换 icon/title/hint/CTA, useNativeStyle=true (走 ContentUnavailableView)
- **PhotoGridLoadingState**: 12 cell shimmer placeholder, edge-to-edge 跟主 grid 一致

**V-1~V-5 已完成**:
- ✅ EmptyStateView V6.61 style enum + 圆形 backdrop + CTA 横向
- ✅ EmptyStateView useNativeStyle 走 macOS 15+ ContentUnavailableView
- ✅ PhotoGridEmptyState V6.61 同步重做
- ✅ PhotoGridLoadingState V5.31 删 padding 防 jumping

**待优化**:
- ❌ **EmptyStateView 圆形 backdrop 120pt** + 56pt icon — 视觉重量偏大, 紧贴 panel 时显得"撑满" (Photos 真版 100-110pt 圆形 + 48pt icon)
- ❌ **EmptyStateView 标题 .title2.semibold** + 副标题限 maxWidth 360pt — 紧贴 panel 边缘时 (.frame(maxHeight: .infinity) 占满) 视觉占比过重
- ❌ **PhotoGridEmptyState useNativeStyle=true** 走 ContentUnavailableView — 但自定义 icon (如 folder / tag / star) 在 ContentUnavailableView 视觉权重跟原 style 撞, 没真用上 style 范式
- ❌ **PhotoGridEmptyState CTA 决策** `if/else` 链 6 分支 (searchText/folder/tag/...) — Photos 真版 smart conditions 用 enum + 函数, 当前决策冗长

### A.6 Toast 区 (ToastView 128 LOC)

**当前实现**:
- 4 type (info/success/warning/error) + icon + tint
- 底部 progress bar (V6.21.4 1.0→0.0 真动画, 之前 hardcode static)
- V6.21.1 加 close button + warning type
- V6.29.1 undo action 闭包 + .foregroundStyle(Color.accentColor) 按钮
- V6.64.1 NSAccessibility.post VoiceOver announcement
- 顶 padding 80pt → 8pt (紧贴 status bar, V6.21.1)

**V-1~V-5 已完成**:
- ✅ 4 type + tint 映射
- ✅ progress bar 真动画
- ✅ close button + undo
- ✅ VoiceOver announcement
- ✅ V6.95.0 删 dead .task 代码

**待优化**:
- ❌ **ToastView progress bar** 用 SwiftUI ProgressView 还是 NSProgressIndicator? — 当前应已用 SwiftUI, 但 progress 1.0→0.0 跟 duration 联动需 onAppear 启 .animation, 视觉是否真动未 IDE 验证
- ❌ **ToastView 背景 .regularMaterial + Radius.popover** — Radius.popover 应是 10pt, Photos 真版 toast 8-10pt 圆角皆可
- ❌ **ToastView shadow** dark mode 0.55 / light 0.15 — Photos 真版 dark mode shadow 偏轻 (0.30-0.40), 当前 0.55 视觉过重
- ❌ **ToastView undo 按钮** 跟 type.tint 区分不够 — Photos 真版 undo 按钮固定 .accentColor (✓ 已有)

### A.7 键盘快捷键 (ContentKeyboardShortcuts 101 LOC)

**当前实现**:
- 10+ 快捷键 (⌘O/⌘N/⌘R/⌘F/⌘C/⌘⇧S/⌘⌃S/⌘Z/⌘⇧Z/⌘0-5/⌥1-3/⌘E/⌘Y/⌘D/⌘↩)
- V3.5.17 拆出独立文件
- V5.13 抽 RatingShortcuts.routes 路由表
- V5.15 砍 ⌘1-6 sidebar smart folder 冲突
- V5.52-8 删 dead arg sidebarSelection

**V-1~V-5 已完成**:
- ✅ 10+ 快捷键全覆盖
- ✅ RatingShortcuts.routes 路由表
- ✅ dead arg 清理

**待优化**:
- ❌ **ContentKeyboardShortcuts 11 快捷键参数** 函数签名 50 行 — 跟 V6.12 / V6.10.1 / V6.58 教训一致, 应抽 settings struct
- ❌ **ContentKeyboardShortcuts 隐藏 Button** `Button("") { ... }.hidden()` — 视觉上无但 keyboardShortcut 仍注册, 验证 IDE 是否稳

---

## B. 14 项可优化方向 (ROI 排序)

### B.1 优先级矩阵

| 优先级 | 项数 | 工作量 | 风险 | 何时做 |
|---|---|---|---|---|
| **P0** 🟢 | 4 | ~1 天 | 低 | **立即 (V-6)** |
| **P1** 🟡 | 6 | ~3 天 | 低 | V-6.5 路线 |
| **P2** 🟠 | 4 | ~1.5 周 | 中 | V1.3.0+ 季度 |

### B.2 P0 高 ROI (1 天, 立即做)

#### **T1. DetailPane EmptyDetailPlaceholder 走 EmptyStateView 范式** (1h)

**问题**: 当前 `EmptyDetailPlaceholder` 仅 "photo icon + 2 行文字" 3 行布局, 跟 V6.61 EmptyStateView 4 style + 圆形 backdrop 范式完全脱节. 紧贴 detail panel 边缘时显单薄, 跟其他 4 态 (trash/duplicates/multi/storage-error) 视觉重量不平衡.

**实施**:
- EmptyDetailPlaceholder 改用 EmptyStateView(.neutral, icon: "photo", useNativeStyle: true)
- 保留"selectAPhoto + hint" 2 行, 走 ContentUnavailableView 范式
- DetailPane 不再单独定义 EmptyDetailPlaceholder, 统一用 EmptyStateView

**风险**: 极低 (EmptyStateView 已 V6.61 充分打磨)

#### **T2. DuplicatesDetailView 保留最新按钮加 destructive 视觉锤** (1h)

**问题**: "保留每组最新" 按钮是 .borderedProminent + .pressable, 但操作实质删除 N-1 张不可逆 (虽然走 undo 但 Photos 真版用红色暗示不可逆). 当前视觉无 destructive 提示.

**实施**:
- 按钮改 `.buttonStyle(.bordered).tint(Palette.destructive)` — 跟 TrashDetailView 永久删除同款
- purgeableCount == 0 时 disabled (已有, 保留)
- onKeepNewestPerGroup 调前后 dispatch toast 提示 (跟 TrashDetailView 一致)

**风险**: 低 (TrashDetailView 范式已成熟)

#### **T3. DetailView 删 dead favorite 按钮** (1h)

**问题**: operationsCard 注释提 "3 高频按钮（收藏/Finder/删除）", 但 V5.7 已删 ❤ 工具栏收藏按钮. DetailView operationsCard 内可能仍有 favorite 按钮 dead code.

**实施**:
- grep DetailView 看 favorite / heart / star.fill 实际出现位置
- 找到 dead 按钮删掉, 跟 V5.7 同步
- operationsCard 改 "Finder / 删除" 2 按钮 + spacing.lg 居中

**风险**: 极低 (dead code 清理)

#### **T4. EmptyStateView 圆形 backdrop 120pt → 100pt** (1h)

**问题**: 120pt 圆形 + 56pt icon 偏大, 紧贴 detail panel / sheet 边缘时显"撑满", 视觉重量过重. Photos 真版 100-110pt 圆形 + 48pt icon 更 sutil.

**实施**:
- backdropFrame 120pt → 100pt
- heroBackdropIcon 56pt → 48pt (Typography.heroBackdropIcon 调)
- 不动 icon 本身 hierarchy (保持 hierarchical rendering mode)
- 测 4 style 视觉重量都正常

**风险**: 极低 (单值调整)

### B.3 P1 中 ROI (3 天, 路线)

#### **T5. SettingsView+Panels panel padding 32pt → 24pt** (1h)

**问题**: 当前 panel 间 padding 32pt 偏松, System Settings 实际 24pt. 5 categories 总占用空间偏大, 尤其小窗口.

**实施**:
- 找 SettingsView+Panels 内 32pt hardcode → 24pt (新增 Spacing token: 复用 Spacing.xxl = 24pt 已存在)
- 保留 navigation 顶 padding 不动 (toolbar 联动)

**风险**: 低 (Spacing token 已有)

#### **T6. OptionListPopoverController row 高度 24pt → 28pt** (1h)

**问题**: row 高 24pt 偏小, 点击 target 不够 (Apple HIG 44pt 建议, 但 popover row 28-30pt 是 Photos 真版范式). 当前 24pt 鼠标精确定位困难.

**实施**:
- row 高度常量 24pt → 28pt
- 跟 RatingRowView 26pt 接近, 视觉对齐
- popover 总高度自动 +N pt (scrollView 容纳)

**风险**: 低 (单常量调整)

#### **T7. PopoverChrome cornerRadius 12pt → 10pt** (1h)

**问题**: PopoverStyle.hostCornerRadius 12pt 偏大, macOS Sonoma+ popover 实际 10pt. 视觉上 12pt 像"卡片"不是"popover".

**实施**:
- PopoverStyle.hostCornerRadius 12pt → 10pt
- 全代码库 grep 用 12pt 的 popover chrome 看是否需要同步 (RatingRowView / CategoryRowView 等 itemCornerRadius 是 6pt, 不动)
- Photos 真版 popover 内部 item corner radius 不变

**风险**: 低 (token 化数值调整)

#### **T8. FilterUnifiedPopoverController section 展开用 Animations.standard** (1h)

**问题**: section 展开/折叠用 `NSAnimationContext.duration = 0.18` (easeInOut), 跟全局 `Animations.standard` = .interactiveSpring 不齐. 视觉调性脱节 (popover 动效跟其他地方 0.2s spring 错拍).

**实施**:
- 0.18s easeInOut → Animations.standard (0.2s interactiveSpring)
- expandAnimationDuration static let 删 (或保留作 fallback)
- chevron 旋转 V5.63-2 NSAnimationContext 同改

**风险**: 中 (AppKit NSAnimationContext 跟 SwiftUI Animation 不同 API, 需要重写)

#### **T9. KeyboardShortcutsSheet kbd style 改芯片描边** (1h)

**问题**: 当前 kbd style 是 monospace Text + .quaternary 背景 (填充) + 圆角. macOS Sonoma+ 真 System Settings 用 RoundedRectangle 描边 + 浅灰背景, 视觉更"芯片化" (有 1pt 边). 当前跟 System Settings 风格对比露馅.

**实施**:
- kbd Text 改 `.background(RoundedRectangle.stroke 1pt secondary.opacity(0.3) + .quaternary.opacity(0.2) fill)`
- 保留 monospace + 圆角 + padding
- 6 section 间 Divider 删, 改 Spacing.lg 分组 (T11 同步)

**风险**: 低 (样式调整)

#### **T10. ContentKeyboardShortcuts 11 参数抽 settings struct** (2h)

**问题**: 函数签名 50 行 (11 闭包 + 3 onRating), 跟 V6.10.1 SidebarView undoManager / V6.12 DetailView duplicateGroupCount 教训一致, 应抽 struct 减少函数参数数量. 当前调用点 ContentView 应该已 long-line warning.

**实施**:
- 抽 `KeyboardShortcutsConfig` struct 持 11 闭包 + 3 rating 字段
- 函数签名 `contentKeyboardShortcuts(config: KeyboardShortcutsConfig)`
- 调用点 ContentView 改传 config (创建一次, 复用)
- V5.13 RatingShortcuts.routes 保留 (内部用)

**风险**: 中 (函数签名变更, 需全调用点更新)

### B.4 P2 低 ROI (V1.3.0+ 季度, 1.5 周)

#### **T11. KeyboardShortcutsSheet 6 section 间 Divider 删** (1h)

**问题**: 6 section 间 Divider 视觉过分割裂, Photos 真版无 Divider, 靠 Spacing.lg 自然分组. 当前 KeyboardShortcutsSheet 6 section 各 1 Divider 跟其他 sheet 范式脱节.

**实施**:
- 6 section 间 Divider 删, 改外层 VStack(spacing: Spacing.lg)
- ScrollView 容纳 (当前已有)
- T9 同步

**风险**: 极低 (删代码)

#### **T12. ToastView shadow dark mode 0.55 → 0.40** (1h)

**问题**: dark mode shadow 0.55 视觉过重, Photos 真版 dark mode toast shadow 0.30-0.40 更 sutil. light mode 0.15 OK 保留.

**实施**:
- shadow colorScheme == .dark opacity 0.55 → 0.40
- radius 14 → 12 (跟 opacity 减少同步)
- y 4 → 3 (shadow 更紧)
- light mode 完全不动

**风险**: 极低 (单值调整)

#### **T13. PhotoGridEmptyState useNativeStyle 决策重审** (2h)

**问题**: PhotoGridEmptyState 走 useNativeStyle=true (ContentUnavailableView), 但 useNativeStyle 时 EmptyStateView 内部 style enum 派生 (圆形 backdrop + tint) 完全没用到 — ContentUnavailableView 自带 icon 渲染. 决策冗余: 要么走 native 完全 native, 要么走 custom 完全 custom.

**实施**:
- 决策: 6 场景中, "无图片 (首次启动)" / "无搜索结果" 2 场景用 useNativeStyle=true (macOS 15+ 用户, 走系统风格)
- 其他 4 场景 (空 folder/tag/duplicates/trash) 走 useNativeStyle=false (custom, V6.61 圆形 backdrop 视觉锤更强)
- 验证 2 场景切换视觉无 jumping

**风险**: 中 (决策变更)

#### **T14. MarkupSheet 加粗细 slider + redo** (3h)

**问题**: MarkupSheet 工具栏 pen / marker / eraser + 颜色, 但无粗细 slider (Photos 真版 Markup 3-4 档粗细). 撤销/重做只 undo, 无 redo, 跟全局 ⌘Z 关系不明.

**实施**:
- 加粗细 slider (3 档: 1pt / 3pt / 6pt) — pen 跟 marker 共用, eraser 固定 18pt
- redo button (在 undo 旁边) — 重做 in-sheet local undo stack
- 当前 undoLastStroke 改为 undo/redo 双 stack (`var paths: [MarkupPath]` + `var redoStack: [MarkupPath]`)
- 跟全局 ⌘Z ImageGalleryUndoManager 关系: in-sheet 操作不进 SwiftData undo (V6.94.1 决策), 仅 in-sheet local

**风险**: 中 (新功能, 需大量测试)

---

## C. 实施计划

### C.1 V-6 P0 4 项 (1 天, 立即)

| 项 | 文件 | 工作量 | 关键改动 |
|---|---|---|---|
| T1 EmptyDetailPlaceholder 走范式 | DetailPane | 1h | 改用 EmptyStateView(.neutral, useNativeStyle: true) |
| T2 Duplicates destructive 视觉 | DuplicatesDetailView | 1h | .tint(Palette.destructive), toast 提示 |
| T3 DetailView 删 dead favorite | DetailView (operationsCard) | 1h | grep + 删 + 改 2 按钮 spacing |
| T4 backdrop 120pt → 100pt | EmptyStateView (Typography) | 1h | 调 2 数值 |

**风险**: 全部低, 单值调整或删 dead code
**预期收益**: 详情区视觉重量平衡, dead code 清理, empty state 范式统一

### C.2 V-6 P1 6 项 (3 天, 路线)

T5-T10, 等 P0 完成后路线推进

### C.3 V-6 P2 4 项 (1.5 周, 季度)

T11-T14, V1.3.0+ 季度路线

### C.4 跟 V-4 / V-5 关系

- V-4: toolbar / immersive / sidebar 3 区域 (12 项 P0/P1/P2)
- V-5: 缩略图 + 网格 1 区域 (12 项 P0/P1/P2)
- **V-6: 详情 / 设置 / Popover / Sheet / Empty / Toast / Keyboard 7 区域 (本次 14 项)**

累计 V-1 ~ V-6 视觉 polish 路线:
- V-1 P0: token 收口 100 字面量 (V-1 P0-1/2, V6.95.3)
- V-2 P1 6 项: Photos 真版感强化 (V6.95.4)
- V-3 P2 7 项: 锦上添花 (V6.95.5)
- V-4 P0/P1/P2 12 项: toolbar / immersive / sidebar 三区域 (V6.95.6 ~ V6.95.12)
- V-5 P0/P1/P2 12 项: 缩略图区 (V6.95.15 ~ V6.95.18)
- **V-6 P0/P1/P2 14 项: 详情/设置/Popover/Sheet/Empty/Toast/Keyboard 七区 (本次)**

---

## D. 报告落盘

本审计: `docs/design/VISUAL-AUDIT-V6-2026-06-28.md`

配合参考:
- `docs/design/VISUAL-AUDIT-V5-2026-06-28.md` (上一轮 缩略图区 12 项)
- `docs/design/VISUAL-AUDIT-V4-2026-06-28.md` (上两轮 toolbar/immersive/sidebar 12 项)
- `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md` (V-1/V-2/V-3 源头)
- `ImageGallery/CHANGELOG.md` (V-1 ~ V-5 实施历史)
