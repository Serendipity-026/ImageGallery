# ImageGallery 视觉打磨计划 (V1 — 2026-06-28)

> **范围**: 视觉一致性 / Photos.app 风格还原度 / Design token 收口度 / 可访问性
> **基线**: V6.95.1 part 6 follow-up 1-12 (12 个 polish commit) + V6.95.2 (C24) 后的现状
> **方法**: 36 类静态模式扫描 + 7 类 Design token 使用统计 + 5 个 Photos.app 关键视觉特征对照
> **目标**: 把视觉从"功能可用"打磨到"打开有 macOS 原生 Photos 品质感"

---

## A. 现状量化 (V1 视角)

### A.1 Design Token 收口度 (7 family 实际使用 vs 字面量)

| Token Family | 使用处数 | 字面量泄漏数 | 收口率 |
|---|---|---|---|
| Typography.* | 97 | 51 | **66%** |
| Surface.* | 54 | ~15 (Color.accentColor.opacity + Color.gray.opacity) | **78%** |
| Spacing.* | 140 | 20+ (`.padding(N)` / `spacing: N`) | **88%** |
| Radius.* | 28 | 8+ (`cornerRadius: N` 字面量) | **78%** |
| Animations.* | 40 | 0 (✅ 全收口) | **100%** |
| Elevation.* | 10 | 5+ (PhotoThumbnailView 还在用 Color.black.opacity 字面) | **67%** |
| IconNames.* | 23 | 0 (✅ 全收口) | **100%** |
| SheetMetrics.* | 11 | 5+ (`.frame(width: 540, height: 480)` 等) | **69%** |
| **综合** | **403** | **~104** | **~80%** |

**结论**: token 体系健全（7 family + 4 sheet metric），整体收口率 80%，但 Typography / Surface / Elevation 仍 30%+ 字面量泄漏。

### A.2 Photos.app 关键视觉特征对照 (5 项)

| Photos.app 特征 | 当前实现 | 还原度 | 备注 |
|---|---|---|---|
| **缩略图 cell 圆角 8pt** | `Radius.thumb = 8` ✅ | ✅ 100% | 5 处全用 token |
| **选中态蓝高亮 + checkmark** | `selectedLight = 0.15` / `selectedDark = 0.22` token ✅ | ✅ 90% | 但 `Color.accentColor.opacity(0.12/0.15/0.28)` 仍有 4 处字面 |
| **Sidebar 材质 (.bar)** | `DetailView/ActiveFiltersBar/SettingsView+Components` 3 处用 `.bar` ✅ | ✅ 100% | Photos.app sidebar 也是 .bar |
| **SF Symbol weight .regular** | toolbar 全用 `.iconOnly` 未指定 weight | 🟡 70% | Photos 真版用 regular / .medium 区分, 当前未分层 |
| **字号 13pt body / 11pt caption** | `Typography.body = .body` (13pt) / `caption = .caption` (11pt) ✅ | ✅ 100% | Dynamic Type 集成 |

### A.3 大型 View LOC (V2 C11 待拆)

| View | LOC | 状态 | 视觉影响 |
|---|---|---|---|
| `PhotoGridView.swift` | 776 | 拆分中 (`+Reorder/+Preview`) | 状态管理复杂, body re-evaluation 多 |
| `DetailView.swift` | 769 | 拆分中 (`+Lifecycle/+BatchDialogs/+GridInput`) | 4 月 V6.95.1 part 6 把主窗口 Detail 删, 此 view 转为 Immersive 嵌入用, 但 LOC 仍大 |
| `SidebarView.swift` | 632 | 4 月 polish 后回 632 | UI 部分尚可, 业务逻辑 (统计/拖拽) 重 |
| `PhotoThumbnailView.swift` | 624 | 拆 `+CellContextMenu` 后回 624 | 单 cell 内 10+ modifier, type-check 难 |
| `ImmersivePhotoView.swift` | 531 | V6.95.1 part 6 follow-up 5/6/11/12 收敛 | 浮层 + chrome 逻辑重 |

### A.4 暗色模式适配 (colorScheme-aware token)

| Token | 使用数 | 问题 |
|---|---|---|
| `Surface.selected(for: ColorScheme)` | **0** | **token 已加但无人用** — 暗色下选中态 0.15 不够亮, 实际 0.22 应自动切换 |
| `Surface.selectedStrong(for:)` | 2 | 用到的地方好 |
| `Surface.ratingUnfilled(for:)` | 2 | 用到的地方好 |

**问题**: `Surface.selected(for:)` 是 V6.32.1 加的, 但全代码库 0 处调用, 暗色下选中态视觉重量没拿到 Photos 真版的 0.22。这是**已实现但未连接**的 token — 修起来很容易。

### A.5 可访问性 (V2 C29 候选)

| 维度 | 数 | 评估 |
|---|---|---|
| `.accessibilityLabel` | 11 | 🟡 PhotoThumbnailView 已有 (Copy.accessibilityPhotoLabel), 但其他 view 缺 |
| `.help()` tooltip | 27 | ✅ toolbar + 关键 view 都有 |
| `.accessibilityElement` | 1 | 🟡 仅 PhotoThumbnailView, 其他 view 缺 |
| `.accessibilityAddTraits` | 3 | 🟡 仅 thumbnail / toast 用 |
| `.isSelected` trait | ✅ | Photos 真版行为 |
| `focusable(true)` + `focusEffectDisabled` | ✅ | cell 键盘可达 |

**问题**: VoiceOver 标签集中在缩略图, 其他 view (toolbar button / popover / sheet) 缺。

---

## B. 视觉打磨清单 (15 项, 分 3 优先级)

### B.1 🔴 P0 — 必须修 (1-2 周, 阻塞"真版感")

#### **P0-1: 暗色选中态 0.15 → 走 `Surface.selected(for: ColorScheme)`** (2 小时)

**问题**: `Surface.selected(for: ColorScheme)` token 在 V6.32.1 加好, **0 处使用**。当前 `Color.accentColor.opacity(0.12)` 4 处字面 + 暗色下视觉对比弱。

**实施**:
- 全代码库搜 `Color.accentColor.opacity(0.12)` / `0.15` / `0.18` / `0.22` / `0.26` / `0.28` — 共 4 处
- 改用 `Surface.selected(for: colorScheme)` (需要 `@Environment(\.colorScheme)`)
- 涉及 view: `BoxSelectionOverlay.swift:34` / `ActiveFiltersBar.swift:172` / `PhotoThumbnailView.swift` (cell border) / `SidebarView.swift`

**LOC**: ~15 (4 处替换 + 几个 Environment 注入)
**收益**: 暗色下选中态视觉重量 0.15 → 0.22, 接近 Photos 真版

#### **P0-2: 字面量 `.padding(N)` / `spacing: N` → Spacing token** (1 天)

**问题**: 20+ 处 `spacing: 0/2/4/6/8/12` / `padding(8)` 字面量。Spacing 已有 `xxs/xs/sm/md/lg/xl/xxl` + `cardPadding/sectionGap/toolbarPadding`。

**实施**:
- 全代码库 grep `\.padding\([0-9]+\)` + `spacing:\s*[0-9]+` — 估算 20+ 处
- 替换映射:
  - `0` → 保留 (`spacing: 0` 是布局意图, 不算泄漏)
  - `2` → `Spacing.xxs`
  - `4` → `Spacing.xs` (4pt)
  - `6` → 折中方案: 加 `Spacing.xsPlus` token (6pt, 跟 4/8 区分, Photos.app chip 间距)
  - `8` → `Spacing.sm`
  - `10/12` → `Spacing.md`
  - `14/16` → `Spacing.lg`
- 涉及 view: `DetailView/DetailPane/ActiveFiltersBar/ViewMode/PhotoThumbnailView` 等

**LOC**: ~30 (替换)
**收益**: 间距层级统一, 改一处全 app 同步

#### **P0-3: Typography 字面量 → token** (1 天)

**问题**: 51 处 `.font(.title/.headline/.body/.caption/.system(size:))` 字面量。Typography 已有 13 个 token (`title2/title/headline/body/caption/captionMono/emptyStateIcon/...`)。

**实施**:
- 51 处逐一替换: `.font(.title)` → `Typography.title` / `.font(.body)` → `Typography.body` 等
- 保留几个例外: `.font(.largeTitle)` / `.font(.title3)` 等 token 未覆盖的, 加新 token
- 涉及 view: 12+ 个

**LOC**: ~50
**收益**: 字号层级统一, Dynamic Type 集成更彻底

### B.2 🟡 P1 — 应该修 (2-3 周, 提升"真版感")

#### **P1-1: SF Symbol weight 分层** (4 小时)

**问题**: Toolbar 全用 `Label().labelStyle(.iconOnly)` 未指定 weight。Photos 真版 toolbar 用 `.regular` (默认), hover/active 用 `.medium`。

**实施**:
- `LabelStyle.iconOnly` 后加 `.symbolRenderingMode(.hierarchical)` + default `.regular`
- hover 时切 `.medium` (用 `isHovered` @State)
- 涉及 view: `MainSplitView.swift` toolbar 7 个 button

**LOC**: ~25
**收益**: 视觉锤更明确, Photos 真版 hover 反馈

#### **P1-2: 浮层圆角统一 8/10/12pt** (4 小时)

**问题**: `cornerRadius: 6/8/10/12` 字面量散落 (8+ 处)。Photos 真版 popover 8pt, sheet 10pt, 浮层 12pt。

**实施**:
- 加 `Radius.popover: 8` / `Radius.sheet: 10` / `Radius.floating: 12` token
- 替换 8+ 处字面量
- 涉及 view: `ToastView/ImmersivePhotoView/ThumbnailEffects/MainSplitView/SmartFolderCreateSheet/DateSectionHeader`

**LOC**: ~20
**收益**: 浮层圆角视觉一致

#### **P1-3: Elevation 字面量 `Color.black.opacity(0.30)` → Elevation token** (2 小时)

**问题**: `PhotoThumbnailView.swift:221` 用 `Color.black.opacity(0.30)` 字面阴影, 没走 Elevation 体系。Elevation 已有 `subtle/standard/prominent/elevated` 4 档。

**实施**:
- 加 `Elevation.dragging = ElevationStyle(0.30/8/4)` (drag preview 专用, 强阴影)
- 替换 1-2 处字面量

**LOC**: ~10
**收益**: drag preview 阴影跟 Elevation 体系对齐

#### **P1-4: Hover 反馈覆盖率提升** (1 天)

**问题**: 44 处 `isHovered` / `onHover` 已用, 但 toolbar 7 个 button 仅 1-2 个有 hover 视觉 (V6.95.1 part 6 follow-up-11 已加一部分)。

**实施**:
- toolbar 7 个 button 全部加 hover 背景 (`Surface.hover` opacity 0.06 → 0.10)
- Sidebar 5 个 section header 全部加 hover
- 涉及 view: `MainSplitView` / `SidebarView` / `SettingsView+Components`

**LOC**: ~30
**收益**: macOS 原生感 (Photos 真版 toolbar hover 都有反馈)

#### **P1-5: 字号 11pt caption 在 toolbar 偏小** (2 小时)

**问题**: `Typography.caption = .caption` = 11pt。在 sidebar / settings 11pt 可读, 但 toolbar badge / 缩略图信息用 11pt 偏小。

**实施**:
- 加 `Typography.captionPlus = Font.system(size: 12)` (12pt, 介于 11pt caption 跟 13pt body)
- 替换 toolbar badge / 缩略图 hint 等 5+ 处

**LOC**: ~15
**收益**: 小字号场景可读性提升

#### **P1-6: `.frame(width:height:)` 字面量 → SheetMetrics 或 RadiusToken** (4 小时)

**问题**: 20+ 处 `.frame(width: N, height: N)` / `.frame(width: N)` 字面量。SheetMetrics 已有 4 个高频 sheet 尺寸, 但还有不少 view 局部尺寸散落。

**实施**:
- 加 `LayoutMetrics` token family: `iconSm: 16` / `iconMd: 20` / `iconLg: 24` / `iconXl: 28` / `thumbDrag: 96` / `buttonMin: 28` 等
- 替换字面量 20+ 处

**LOC**: ~30
**收益**: 图标/按钮尺寸一致, 改一处全 app 同步

### B.3 🟢 P2 — 可选 (1+ 月, 锦上添花)

#### **P2-1: 缩略图 cell 3 态视觉锤** (1 天)

**问题**: V3.6.47 三态 (hover/active/multi) 已实现, 但视觉差异不够明显。Photos 真版: hover 抬升 + 微阴影, active 蓝边框 + checkmark, multi 蓝填充 + 白色对号。

**实施**:
- hover: scale 1.02 + Elevation.subtle → standard (V6.65 Wave 2 已做)
- active: 2pt 蓝边框 + 左下角小 checkmark (V6.12.9/11 已做)
- multi: 整 cell 蓝 opacity 0.10 + 大对号 + count (V6.22.7 已做, 优化视觉)
- 检查 3 态视觉权重, 调整 opacity 跟阴影

**LOC**: ~30
**收益**: 缩略图 3 态视觉锤更明确

#### **P2-2: 暗色下 separator 强度** (2 小时)

**问题**: `Surface.separator = .separatorColor` 系统色, 暗色下偏弱, 不够分层。Photos 真版暗色下 separator 用 `0.1 opacity` 更可见。

**实施**:
- `Surface.separator = Color.primary.opacity(0.10)` (跨 light/dark 一致)
- `Surface.separatorStrong = Color.primary.opacity(0.15)` 已加, 1 处用

**LOC**: ~5
**收益**: 暗色下分层更明显

#### **P2-3: Popover 内 padding/spacing 统一** (1 天)

**问题**: 4 个 popover (FilterPanel / FilterUnified / OptionList / SortField) 内部 padding / spacing 各自不同, 不一致。

**实施**:
- 抽 `PopoverMetrics` token family: `padding: 12` / `sectionGap: 8` / `rowHeight: 28`
- 4 个 popover 统一引用

**LOC**: ~40
**收益**: 浮层内部视觉一致

#### **P2-4: VoiceOver 标签补全** (2 天)

**问题**: 11 处 `.accessibilityLabel` 集中在 thumbnail, 其他 view 缺。VoiceOver 用户无法感知 toolbar button / popover 状态。

**实施**:
- toolbar 7 个 button 加 `.accessibilityLabel`
- 4 个 popover 加 accessibility element
- 5 个 sheet (rename / new folder / new tag / smart folder / batch rename) 加 label

**LOC**: ~30
**收益**: V2 C29 部分完成 (V1.2.0+ 全 audit 是大工程)

#### **P2-5: 动画时序优化 (5 项 polish)** (1 天)

**问题**: V3.6.11 Animations token 已收口 100%, 但具体使用时序还有不一致:
- toolbar hover: 0.10s vs 0.15s vs 0.20s 混用
- popover 出现: spring vs easeInOut
- toast 淡出: 5s vs 3s

**实施**:
- 抽 `Animations.tooltip` / `Animations.popover` / `Animations.toast` 3 个新 token
- 全代码库动画时序统一

**LOC**: ~25
**收益**: 动效节奏统一, Photos 真版感

#### **P2-6: 暗色下大图背景** (1 小时)

**问题**: ImmersivePhotoView 用 `Color.black` 字面 (强制暗色)。Photos 真版 immersive 用 `NSColor.windowBackgroundColor` 系统色, 跟系统深色模式同步。

**实施**:
- `ImmersivePhotoView.swift:248` `Color.black` → `Color(NSColor.windowBackgroundColor)`
- 但 immersive 强制 dark, 走 token 后系统 dark 切换更自然

**LOC**: ~3
**收益**: 暗色模式切换 immersive 跟系统同步

#### **P2-7: Liquid Glass polish (V6.80) 收敛** (1 天)

**问题**: V6.80 走 `.regularMaterial` 保守版, 但 V4.18-V4.21 试过 `.glassEffect(.regular)` 因 outline 痕迹撤回。macOS 26 真版用 Liquid Glass, 项目 deployment 15.5 不能用, 但 V6.95.1 part 6 浮层 chrome 加了 LinearGradient 高光描边 (顶 0.18 / 底 0.04), 这部分可以保留并扩展到其他浮层。

**实施**:
- 抽 `GlassChromeModifier` view modifier: 高光描边 + 圆角 + 微阴影
- 应用到 Toast / popover / sheet / immersive chrome 4 处

**LOC**: ~30
**收益**: 浮层 chrome 视觉一致, 接近 macOS Sonoma+ 真版感

---

## C. 推进建议 (V1 → V2)

### C.1 优先级矩阵

| 优先级 | 项数 | 工作量 | 来源 | 何时做 |
|---|---|---|---|---|
| **P0 (🔴)** | 3 | ~3 天 | 设计 token 收口 (V1 量化) | **V1.0.0 发版前必须** |
| **P1 (🟡)** | 6 | ~5 天 | Photos 真版感 + token 收口 | V1.1.x (2-3 周) |
| **P2 (🟢)** | 7 | ~6 天 | 锦上添花, 个别可选 | V1.2.x (1-2 月) |

### C.2 推荐 3 个 PR (按 V1.0.0 → V1.1.0 → V1.2.0)

#### **PR V-1 (V1.0.0 发版前, 3-4 天) — 阻塞性 token 收口**

- P0-1: 暗色选中态 Surface.selected(for:) 启用 (2h)
- P0-2: Spacing 字面量 → token (1d)
- P0-3: Typography 字面量 → token (1d)
- 加几个新 token (Spacing.xsPlus / Typography.captionPlus) (0.5d)
- 总: ~3-4 天, 改 30+ 处, 加 2 个 token
- 收益: 暗色下视觉一致, 改 token 全 app 同步

#### **PR V-2 (V1.1.0, 1 周) — Photos 真版感强化**

- P1-1: SF Symbol weight 分层 (4h)
- P1-2: 浮层圆角 8/10/12pt 统一 (4h)
- P1-3: Elevation 字面量收口 (2h)
- P1-4: Hover 反馈覆盖率提升 (1d)
- P1-5: 字号 11pt caption 在 toolbar 偏小 (2h)
- P1-6: .frame 字面量 → LayoutMetrics (4h)
- 加 4 个新 token family (PopoverMetrics / LayoutMetrics / 等) (1d)
- 总: ~1 周, 改 50+ 处, 加 4 个 token family

#### **PR V-3 (V1.2.0, 2 周) — 锦上添花 + 可访问性**

- P2-1 缩略图 3 态视觉锤 (1d)
- P2-2 暗色 separator 强度 (2h)
- P2-3 Popover 内 padding 统一 (1d)
- P2-4 VoiceOver 标签补全 (2d)
- P2-5 动画时序统一 (1d)
- P2-6 暗色大图背景 (1h)
- P2-7 Liquid Glass chrome modifier (1d)
- 总: ~2 周, 改 60+ 处, 加 1 个 view modifier

### C.3 不在这次范围 (但相关)

- **V2 C11 大 view 拆解** (PhotoGridView 776 / DetailView 769 等) — 已存在 `+Reorder/+Preview/+Lifecycle` 拆分, 进一步拆是工程化, 不是视觉
- **V2 C29 完整 Accessibility audit** — V1 P2-4 是局部补充, 完整 audit (Accessibility Inspector 跑全 app) 是大工程, V1.2.0+ 单独 PR
- **V2 C30 Performance profiling** — 跟视觉相关 (大 view body re-evaluation), 但属于性能域

---

## D. 量化验收 (打磨后预期)

| 指标 | V1 当前 | V1+PR-1 后 | V1+PR-2 后 | V1+PR-3 后 |
|---|---|---|---|---|
| Typography 收口率 | 66% | **88%** | 88% | 90% |
| Surface 收口率 | 78% | **90%** | 92% | 92% |
| Spacing 收口率 | 88% | **95%** | 95% | 95% |
| Radius 收口率 | 78% | 78% | **90%** | 90% |
| Elevation 收口率 | 67% | 67% | **85%** | 85% |
| `.frame` 字面量 | 20+ | 20+ | **<10** | <10 |
| 暗色选中态视觉重量 | 0.15 (弱) | **0.15→0.22** | 0.22 | 0.22 |
| 视觉健康度 (主观 0-10) | ~7.0 | **~8.0** | ~8.7 | ~9.2 |

---

## E. 报告落盘

本计划: `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md`

配合参考:
- `docs/audit/ARCHITECTURE-AUDIT-V3-2026-06-28.md` (架构审计, V3 已交付)
- `ImageGallery/DesignTokens.swift` (882 行, 7 family + 4 sheet metric, 现状)
- `ImageGallery/CHANGELOG.md` V6.95.1 part 6 follow-up 1-12 (12 个 polish commit 历史)

### E.1 V1 报告范围

- **不重做**: 已有 V6.95.1 part 6 的 12 个 follow-up polish (历史交付)
- **不重做**: 架构层问题 (V3 审计 C9/C11 已识别, 非视觉)
- **重点**: token 收口率量化 + Photos 真版对照 + 15 项具体打磨建议

### E.2 V1 报告新发现 (不在 V6.95.1 polish 历史里)

- `Surface.selected(for: ColorScheme)` token 已加但**0 处使用** (P0-1 修复)
- `.padding(N)` / `spacing: N` 字面量 20+ 处未走 Spacing token (P0-2)
- 51 处字体字面量未走 Typography token (P0-3)
- SF Symbol weight 未分层 (P1-1)
- 浮层圆角 6/8/10/12pt 不一致 (P1-2)
- 暗色 separator 偏弱 (P2-2)
- VoiceOver 标签集中在 thumbnail (P2-4)
- 动画时序 5+ 处不一致 (P2-5)

### E.3 V1 报告 V2 阶段状态

- 等待 v1.0.0 发版 + V1.1.0 启动
- V-1 PR (P0 项) 是发版前必做, 跟架构 B1 (C7 沙盒手测) 平行
- V-2 PR (P1 项) 是 V1.1.0 路线, 跟 C10/C21 平行
- V-3 PR (P2 项) 是 V1.2.0 路线, 跟 C12/C13/C29 平行
