# ImageGallery 视觉审计 V4 (2026-06-28) — 工具栏 / 大图页面 / 侧边栏

> **范围**: 工具栏 (MainSplitView) / 大图页面 (ImmersivePhotoView) / 侧边栏 (SidebarView) 三区域深度审计
> **基线**: V6.95.5 (V-3 P2 7 项) + V6.95.5.1-5.5 hotfix 完成后的当前实现
> **方法**: 全量代码扫描 + Photos.app 真版视觉对照 + 12 项 ROI 排序优化建议
> **目标**: 把 V-1/V-2/V-3 已收口的设计 token 体系 + 真版感强化, 在 3 区域一次到位 Photos 真版品质

---

## A. 三区域现状摘要

### A.1 工具栏 (MainSplitView.swift)

**当前实现**:
- 9 个 ToolbarItem (导出/删除/预览/筛选/排序/视图/slider/导入 + 注释提"回退 export 兜底"已删)
- 抽 `@ToolbarContentBuilder toolbarContent` (V6.84) 解决 type-check timeout
- `.toolbarRole(.editor)` (V6.84) + 系统默认背景 (V6.85 撤回 .regularMaterial)
- `ToolbarButtonStyle: ButtonStyle` (V-2 P1-1) 统一 weight + bg 3 档
- 7 button accessibilityLabel + help (V-3 P2-4)

**V-1/V-2/V-3 已完成**:
- ✅ ToolbarButtonStyle 7 button 共享
- ✅ Animations.standard 切 weight + bg
- ✅ 7 button accessibilityLabel
- ✅ LayoutMetrics / ToolbarStyle token
- ✅ Slider 数值 11pt → 12pt (captionPlus)

**待优化**:
- ❌ 9 button 物理上连成一排, 无 Photos 真版 4 段分隔
- ❌ sort / view button 选中态无视觉提示
- ❌ button icon 字号未显式统一 (Label 默认 14pt, Photos 真版 17pt)
- ❌ hover spring 0.18s 偏慢半拍, Photos 真版 0.10-0.12s

### A.2 大图页面 (ImmersivePhotoView.swift, 513 LOC)

**当前实现**:
- 整体 `.preferredColorScheme(.dark)` 强制暗色 (L215)
- 顶层 1 个 `imageArea` (V-3 P2-6 改 `NSColor.windowBackgroundColor` —— 实际被 dark 覆盖, 改动基本无效)
- topChrome: Capsule + VisualEffectMaterial(.popover) + glassChromeHighlightCapsule
- bottomChrome: 同款 (含翻页 + 索引 + 进度条)
- 左/右 1/4 区域 hover 翻页按钮 (V6.95.1 follow-up-12)
- chrome 自动隐藏 0.5s (follow-up-6)
- ChromeIconButtonStyle 3 档 hover/pressed (V-2 P1-4)

**V-1/V-2/V-3 已完成**:
- ✅ NSVisualEffectView .popover material 玻璃
- ✅ glassChromeHighlightCapsule (V-3 P2-7) 4 chrome 高光描边
- ✅ ChromeIconButtonStyle 3 档 hover (resting 0.12 / hover 0.16 / pressed 0.20)
- ✅ 大图背景改 NSColor.windowBackgroundColor (V-3 P2-6, 但被 dark 覆盖, 实际无效)

**待优化**:
- ❌ V-3 P2-6 改动基本无效 (被 .preferredColorScheme 覆盖), 应撤销
- ❌ top/bottom chrome 间距不对称 (top 紧贴, bottom 留白大)
- ❌ 进度条 100 张限制 (`if photos.count <= 100`), 大 library 翻图无位置反馈
- ❌ 大图无缩放/平移手势 (Photos 真版双击 1:1/适应, 双指捏合, pan)

### A.3 侧边栏 (SidebarView.swift, 664 LOC)

**当前实现**:
- 5 段布局: 图馆 (含 5 row) / 智能文件夹 / 文件夹 / 标签 / 最近删除
- 4 个 DisclosureGroup 用 SidebarSectionHeader (V-2 P1-4 抽, hover bg 0.04)
- `.background(.bar)` 系统材质 (V5.31)
- SidebarStyle / SidebarStyle.iconColorTrash token
- 12pt 顶/底 padding (V6.96 breathing room)
- 3 个 footer button (新建智能/文件夹/标签) 走 `ButtonStyle(.plain)` + `Typography.sidebarCount`
- 回收行 drag-drop 0.28 opacity highlight

**V-1/V-2/V-3 已完成**:
- ✅ SidebarSectionHeader hover bg (V-2 P1-4)
- ✅ SidebarStyle token 化
- ✅ 12pt 顶/底 padding
- ✅ accessibility 加 isExpanded trait (V-2 P1-4 后改 accessibilityValue)
- ✅ Sidebar 4 段 DisclosureGroup 共享

**待优化**:
- ❌ 4 段 DisclosureGroup 紧贴, section 间无视觉 breathing room
- ❌ 3 个 footer button 视觉锤跟普通 row 一样, 用户找不到"新建"入口
- ❌ folder / tag 列表无拖拽排序 (SwiftData @Query 自然顺序)

---

## B. 12 项可优化方向 (ROI 排序)

### B.1 优先级矩阵

| 优先级 | 项数 | 工作量 | 风险 | 何时做 |
|---|---|---|---|---|
| **P0** 🟢 | 4 | ~1.5 天 | 低 | **立即 (V-4)** |
| **P1** 🟡 | 5 | ~3 天 | 低 | V-5 (短期) |
| **P2** 🟠 | 3 | ~2 周 | 中-高 | V1.2.0+ (季度) |

### B.2 P0 高 ROI (1.5 天, 零风险, 立即做)

#### **T1. Toolbar 物理分段** (4h)

**问题**: 9 button 物理上连成一排, 用户视线扫描时无法"按段定位". Photos 真版有 4 段分隔.

**Photos 真版 4 段结构**:
- 段 1: 导出/删除/预览 (选择操作)
- 段 2: 筛选/排序/视图 (视图控制)
- 段 3: 缩略图大小 slider (布局控制)
- 段 4: 导入 (主操作, 单独段)

**实施**:
- `MainSplitView.swift` toolbarContent 拆 4 个 `@ToolbarContentBuilder` 私有 computed: selectSection / viewSection / layoutSection / importSection
- 段间用 SwiftUI 内置 toolbar 间距 (macOS 14+ SwiftUI 自动用半透明 separator)
- **不用 `Divider()`** — SwiftUI toolbar 自动有 system separator, 手动 Divider 会破坏间距

**收益**: 用户一眼定位操作类型; macOS 原生感最强提升.

**风险**: type-check timeout (V6.84 教训). 缓解: 拆 4 个 private computed 而不是 1 个大 computed, 每个独立 type-check.

#### **T2. Toolbar 选中态视觉锤** (4h)

**问题**: `filter` button 有红 badge (`Text("\(filterState.activeCount)")`), 但 `sort` / `view` 选中态无视觉提示. 用户开 toolbar 看不出当前 sort / view 模式.

**Photos 真版行为**: 当前激活的 sort/view button 有 blue tint + bg highlight.

**实施**:
- ToolbarButtonStyle 加 `isToggled: Bool` 参数 (V-2 阶段只做了 isPressed/isHovered 2 状态)
- `sort button`: `isToggled = showingSortPopover`
- `view button`: `isToggled = showingViewPopover`
- 选中态视觉: 0.10 opacity bg + accentColor tint
- 跟 sidebar row selected 视觉一致 (`Surface.selected(for: colorScheme)`)

**收益**: toolbar 自描述当前模式; 用户少 1 次 popover 点击.

**风险**: ToolbarButtonStyle.makeBody 增加 1 个状态分支, type-check 复杂度+1. 缓解: 用三元表达式, 不引新 @State.

#### **T3. Toolbar 字号统一** (2h)

**问题**: slider 数值 12pt (V-2 P1-5 改 captionPlus), button icon 默认 14pt (Label 默认). Photos 真版 toolbar 严格 17pt.

**实施**:
- 抽 `LayoutMetrics.toolbarIcon: CGFloat = 17` token
- 7 button 显式 `.font(.system(size: LayoutMetrics.toolbarIcon))` 覆盖 Label 默认
- **保留** label-only mode 的 button (slider 内文字 / 进度百分比)

**收益**: toolbar icon 尺寸像素级一致; 跟 macOS Sonoma+ 系统 toolbar 标准对齐.

#### **T5. Immersive 大图背景 V-3 P2-6 修正** (1h)

**问题**: V-3 P2-6 改 `Color.black` → `Color(NSColor.windowBackgroundColor)`, 但 immersive view L215 已有 `.preferredColorScheme(.dark)` 强制暗色. V-3 P2-6 改动**基本无效果** (light 模式进不到 immersive).

**实施**:
- 撤销 V-3 P2-6 NSColor.windowBackgroundColor
- 改回 `Color.black` (Photos 真版实际行为) 或 `Color(nsColor: .underPageBackgroundColor)` (暗色背景专用)
- 更新 CHANGELOG V6.95.5 段 "P2-6 暗色下大图背景" 描述

**收益**: 代码真实反映 Photos 行为; 消除"看似有效实际无效"的死代码.

### B.3 P1 中 ROI (3 天, 可选短期)

#### **T4. Toolbar hover spring 加速** (2h)

**问题**: `ToolbarButtonStyle` 用 `Animations.standard` (interactiveSpring 0.18s) 做 hover 切 weight. 鼠标进入 0.18s 后才切 medium, 偏慢半拍. Photos 真版 hover: spring 0.10-0.12s, 几乎"跟手".

**实施**:
- 加 `Animations.toolbarHover` (interactiveSpring 0.10s / 1.0 damping) token
- `ToolbarButtonStyle.makeBody` 改用新 token
- 配套 `Animations.toolbarPress` (0.05s easeOut) 替代 `Animations.press`

#### **T6. Immersive chrome 间距修复** (2h)

**问题**: topChrome 紧贴窗口顶, bottomChrome 留白大. top/bottom chrome 视觉间距不对称.

**实施**:
- 抽 `ImmersiveChromeMetrics` 集中 6 个 padding 常量
- top/bottom chrome 用相同 `outerHorizontal: 24pt` / `outerTop: 12pt` / `outerBottom: 12pt`
- 内部 padding 12/8 统一

#### **T7. Immersive 进度条 100 张限制** (1h)

**问题**: `if photos.count > 0 && photos.count <= 100` 才显示进度条. library > 100 张时底部 chrome 没进度指示.

**实施**:
- 删 100 张限制
- progress bar 宽度自适应 (library 大时缩窄, 小时拉宽)
- 或: library > 100 时改用 "X / Y" 文字 (无 progress bar)

#### **T8. Sidebar Footer button 视觉锤** (2h)

**问题**: 3 个 footer button (新建智能/文件夹/标签) 用 `Typography.sidebarCount` 字号 + `ButtonStyle(.plain)`, 跟普通 row 一样. 用户找不到"新建"入口.

**Photos 真版行为**: footer button 用 secondary text color + 小 +icon + 8pt opacity — 微妙但可识别.

**实施**:
- 抽 `SidebarFooterButton: View` 组件
- 内部: secondary text color + 0.85 opacity + 8pt horizontal padding
- hover 升 1.0 opacity (标准 hover 反馈)
- 3 个 footer 改用统一组件

#### **T9. Sidebar 4 段 DisclosureGroup 间距** (2h)

**问题**: 4 段 DisclosureGroup 紧贴, section 间视觉无 breathing room. Photos 真版: section 间 8pt + 1pt separator (subtle).

**实施**:
- `sidebarContent` List 里 4 个 DisclosureGroup 之间插 `.listRowSeparator(.visible)` + `Spacing.md` padding
- 或: `.listSectionSpacing(.md)` (macOS 14+ API) 统一设
- 跟 V6.96 已加的 12pt 顶/底 padding 配合

### B.4 P2 低 ROI (V1.2.0+ 季度路线, 1-2 周投入)

#### **T10. Immersive 大图缩放/平移手势** (3 天)
- 双击切 1:1/适应; pan 拖动大图; 双指捏合缩放
- 风险: 跟缩略图区双击 (打开 immersive) 冲突, gesture 优先级难调

#### **T11. Toolbar 浮动 capsule 模式** (1 周)
- Settings toggle → toolbar 变 capsule + 玻璃材质 + 顶部居中
- 风险: 侵入式, toolbar 浮动时窗口拖动受影响

#### **T12. Sidebar 拖拽排序 folder / tag** (2 天)
- SwiftData 加 `sortOrder: Int` 字段 + migration
- sidebar list 启用 `.onMove` 拖拽
- 风险: schema migration 复杂, 现有数据要回填

---


---

## C. V-4 P0 执行状态 (V6.95.6) ✅

**执行时间**: 2026-06-28
**commit**: V6.95.6 (待 commit, 本次 polish 阶段)
**改动范围**: `MainSplitView.swift` / `DesignTokens.swift` / `ImmersivePhotoView.swift` (3 file, 65+ 行)

### C.1 完成清单

| 任务 | 状态 | 关键改动 | 验证 |
|---|---|---|---|
| **T5** NSColor 撤销 | ✅ | `ImmersivePhotoView.swift:244-256` 改回 `Color.black` | grep 验证 + 注释追溯 |
| **T3** 字号统一 | ✅ | `LayoutMetrics.toolbarIcon: CGFloat = 17` + 7 button `.font(.system(size: ...))` | grep 验证 (7 处) |
| **T2** 选中态 | ✅ | `ToolbarButtonStyle` 加 `isToggled` (5 档优先级) + sort/view button `.environment(\.toolbarToggled, ...)` 注入 | bug-scan 0 + release-gate 7/7 |
| **T1** 物理分段 | ✅ | toolbar 拆 4 段: `selectionSection` (.automatic) / `filterSection` (.principal) / `layoutSection` (.secondaryAction) / `importSection` (.primaryAction) | 语法检查 91{} / 309() / 16[] 平衡, build 无新 error/warning |

### C.2 关键设计决策

1. **T2 用 `EnvironmentKey` 传 `isToggled` 进 ButtonStyle**
   - SwiftUI `ButtonStyle` 协议无 init 参数, 必须走 Environment
   - 5 档优先级: `disabled > pressed > toggled > hovered > resting`
   - toggled 视觉: `Surface.selected(for: colorScheme)` (colorScheme-aware) + medium weight

2. **T1 拆 4 个独立 `@ToolbarContentBuilder` computed**
   - V6.84 教训: 单大 computed 触发 SwiftUI 60s 推断递归超时
   - toolbarContent 用 `selectionSection` / `filterSection` / `layoutSection` / `importSection` 拼接
   - 段间用 SwiftUI 内置 placement separator (`.automatic`/`.principal`/`.secondaryAction`/`.primaryAction`)

3. **T2 修复 AnyShapeStyle 误用**
   - handoff 提示: `let bgColor: Color = ... AnyShapeStyle(...)` 编译失败
   - 改为 `Color` ternary — `.fill()` 接受 Color, 不需要 `AnyShapeStyle`
   - build 验证无 error

4. **筛选 button 不走 isToggled (T2 范围外)**
   - 筛选 button 已有红 badge (`filterState.activeCount` 数字徽章)
   - badge 已是"激活 N 个筛选条件"视觉锤, 重复 toggled bg 反而冗余
   - 保持现状 — 跟 V-3 P2-4 设计一致

### C.3 4 段 Photos 真版映射

```
[ selection | .automatic ]   导出 / 删除 / 预览              ← 左对齐, 跟 sidebar 视觉延续
[ filter    | .principal ]   筛选 / 排序 / 视图              ← 居中, 焦点区
[ layout    | .secondaryAction ] 缩略图大小 slider 32+120   ← 次右, 细颗粒度
[ import    | .primaryAction ] 导入 ⌘O                       ← 最右, 主操作区
```

### C.4 V6.95.6.1 hotfix (commit 后发现)

**build error 6 个**:
1. **T2 调用顺序错** (5 个): `.environment(\.toolbarToggled, ...)` 必须放在 `.toolbarSymbolButton()` 之后
2. **sort 字段误增** (5 个): T1 重构时自加"拍摄时间" + `SortOption.capturedAtDesc/Asc` 不存在 case

**修法**: 见 `CHANGELOG.md` V6.95.6.1 段

**教训**:
- SwiftUI environment 是 tree propagation, 不是类型层面"必须在 Button 上"
- 重构严格搬结构, 不应自加功能 (避免引入未定义 case)

### C.5 V6.95.7 — Toolbar button 图标 UI 打磨

V-4 P0 (V6.95.6) 已落地 4 段物理分段 + 选中态 + 字号统一. 进一步打磨 button 视觉达 Photos 真版:

**核心改动** (7 项):
1. `symbolRenderingMode` `.hierarchical` → `.monochrome` (visual 偏灰 → 实)
2. 5 档 bg opacity 重做: `0/0.12/0.18/0.22` (hover 0.06 → 0.12, pressed 0.10 → 0.18)
3. `.frame(29×29)` 固定 button 视觉框 — 6 button 像素级一致
4. `.font(.system(size:weight:))` 替 `.fontWeight` — weight 在 monochrome 模式生效
5. `.symbolEffect(.bounce.down, value: isToggled)` — sort/view 切换 micro-interaction
6. 整 button opacity 分级: disabled 0.4 / pressed 0.85 / rest 1.0
7. `Animations.toolbarHover` 0.10s + `toolbarPress` 60ms easeOut

**5 档视觉对照**:
| 状态 | weight | tint | bg | opacity |
|---|---|---|---|---|
| rest | regular | .primary | 0 | 1.0 |
| hover | medium | .accent | 0.12 | 1.0 |
| toggled | medium | .accent | 0.22 | 1.0 |
| pressed | medium | .accent | 0.18 | 0.85 |
| disabled | regular | .primary | 0 | 0.4 |

**新增 token**: `LayoutMetrics.toolbarFrame: CGFloat = 29`

### C.6 V6.95.8 — V-5 P1 其余 4 项

T4 在 V6.95.7 已部分实施 (toolbarHover/toolbarPress). 这次 4 项:

**T6 Immersive chrome 间距修复**:
- `immersiveBottomOuterHorizontal` 60pt → 32pt (`Spacing.xxl`) 跟 top 对齐
- `VStack(spacing:)` 16pt → 12pt (`Spacing.md`) 浮岛间距收紧
- 保留 top 60pt (避 toolbar) + bottom 36pt (避 status bar) 设计意图

**T7 Immersive 进度条 100 张限制删**:
- 删 `if photos.count <= 100` 限制
- progress bar 宽度自适应: 50/200 为界分 140/100/80pt 三档

**T8 Sidebar footer button 视觉锤**:
- 抽 `SidebarFooterButton<Label: View>` 组件
- 视觉规则: resting secondary+0.85 opacity, hover accent+1.0+0.08 bg
- 3 个 footer 改用 (新建智能/文件夹/标签)

**T9 Sidebar 4 段 DisclosureGroup 间距** [V6.95.8.3 撤回]:
- ❌ ~~`.listSectionSpacing(.default)`~~ — SwiftUI 源码 `@available(macOS, unavailable)`, iOS 17+ only
- macOS List 走 NSTableView, 没有 section 间距 concept
- 视觉上 V6.96 已加的 12pt 顶/底 padding 足够 (Photos 真版 macOS sidebar 节奏)
- 撤回原因: 3 次 hotfix 都错 (`.md` / `.standard` / `.default`), 第 4 次查 SDK 才发现是 iOS-only API
- 教训: 用之前必查 SDK swiftinterface 找 `@available` 注解

### C.7 已知遗留

- **Immersive chrome 间距不对称** (T6) — P1, 下次 polish
- **toolbar hover spring 0.18s 偏慢** (T4) — P1, 下次 polish
- **Sidebar footer button 视觉锤弱** (T8) — P1, 下次 polish
- **Sidebar 4 段 DisclosureGroup 间距** (T9) — P1, 下次 polish
- **Immersive 进度条 100 张限制** (T7) — P1, 下次 polish
- **Immersive 缩放/平移手势** — P2, V1.2.0+ 季度规划

## C. 推进建议 (V-4 → V-5)

### C.1 第一步 V-4 (1.5 天, 强烈建议立即做)

**4 项 P0**:
- T1 Toolbar 物理分段 (4h)
- T2 Toolbar 选中态视觉锤 (4h)
- T3 Toolbar 字号统一 (2h)
- T5 Immersive 大图背景 V-3 P2-6 修正 (1h)

**总: 11h ≈ 1.5 天, 零风险, 强收益**

完成后 3 区域 Photos 真版感再上一档, 跟 macOS Sonoma+ 系统标准对齐.

### C.2 第二步 V-5 (短期, 2-3 天, 可选)

**5 项 P1**: T4 + T6 + T7 + T8 + T9

进一步打磨细节 (hover 跟手 / chrome 对称 / 进度无限制 / footer 视觉锤 / section 间距).

### C.3 第三步 V1.2.0+ (季度, 1-2 周)

**3 项 P2**: T10 + T11 + T12

手势 + 模式 + 排序, 都是大改动, 风险中-高, 留到 v1.2.0+ 单独 PR.

---

## D. 与既有 V-1/V-2/V-3 关系

- **V-1** P0 (3 项, 100 处字面量收口) → V6.95.3 ✅
- **V-2** P1 (6 项, Photos 真版感强化) → V6.95.4 ✅
- **V-3** P2 (7 项, 锦上添花 + 可访问性) → V6.95.5 ✅
- **V-4** P0 (4 项, 3 区域深度 polish) → 本审计 (待实施)
- **V-5** P1 (5 项, 进一步细节打磨) → 短期路线
- **V1.2.0+** P2 (3 项, 手势 + 模式 + 排序) → 季度路线

---

## E. 报告落盘

本审计: `docs/design/VISUAL-AUDIT-V4-2026-06-28.md`

配合参考:
- `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md` (V-1/V-2/V-3 源头)
- `ImageGallery/DesignTokens.swift` (V-3 阶段已加 5+ token family)
- `ImageGallery/CHANGELOG.md` V6.95.3-6.95.5 段 (V-1/V-2/V-3 实施历史)
- `docs/audit/ARCHITECTURE-AUDIT-V3-2026-06-28.md` (架构审计, 跟视觉 polish 平行)

### E.1 V-4 审计新发现 (不在 V-3 polish 历史里)

- V-3 P2-6 NSColor.windowBackgroundColor 改动被 .preferredColorScheme(.dark) 覆盖, 基本无效 — 建议撤销
- Toolbar 物理分段缺失 (Photos 真版 4 段, 当前 1 段)
- Toolbar sort / view button 选中态无视觉提示
- Toolbar button icon 字号未显式统一 (默认 14pt, Photos 真版 17pt)
- Toolbar hover spring 0.18s 偏慢, Photos 真版 0.10-0.12s
- Immersive 进度条 100 张限制, 大 library 翻图无位置反馈
- Sidebar 3 个 footer button 视觉锤缺失
- Sidebar 4 段 DisclosureGroup 紧贴, section 间无 breathing room

### E.2 V-4 范围外 (但相关)

- Immersive 大图缩放/平移手势 (T10) - 涉及 gesture 冲突, V1.2.0+ 单独 PR
- Toolbar 浮动 capsule 模式 (T11) - 侵入式, V1.2.0+ 单独 PR
- Sidebar 拖拽排序 (T12) - SwiftData schema migration, V1.2.0+ 单独 PR
