# ImageGallery 视觉审计 V5 (2026-06-28) — 缩略图 + 网格

> **范围**: PhotoGridView (776) + PhotoThumbnailView (637) + PhotoRowView + PhotoGridLayoutView + DateSectionHeader + CellContextMenuModifier — 主内容区深度审计
> **基线**: V-4 (P0/P1/P2 全部完成) + V6.95.7 toolbar button 图标 UI 打磨后的当前实现
> **方法**: 全量代码扫描 + Photos.app 真版视觉对照 + 12 项 ROI 排序优化建议
> **目标**: 缩略图区一次到位 Photos 真版品质 (用户 80% 时间在缩略图区, ROI 最高)

---

## A. 缩略图区现状摘要

### A.1 PhotoThumbnailView (637 行, 含 PhotoCellContent sub-view)

**当前实现**:
- 3 态 image: loaded (.fill) / loading (shimmer skeleton) / failed (exclamationmark + retry)
- CellSelectionState 3 档: none / single / multi (borderWidth 0/2/2, tintOpacity 0/0.10/0.18)
- V6.65 hover lift: 1.02 scale + Elevation.subtle → standard 渐变
- V6.95.5 fadeIn: 0.1s 加载完淡入 (token 化)
- 3-tier contextMenu (视图/编辑/分享) — V6.29.3
- 拖拽: ConditionalDraggableModifier, 已选 cell 才能拖出

**V-1/V-2/V-3/V-6 已完成**:
- ✅ CellSelectionState 3 档 + accent tint (V3.6.51)
- ✅ hover 1.02 scale + Elevation 渐变 (V6.65 / V-3 P2-1)
- ✅ loading shimmer skeleton (V4.4.0)
- ✅ fadeIn 0.1s 收口 (V-3 P2-5)
- ✅ contextMenu 3-tier grouping (V6.29.3)
- ✅ conditional .draggable (V6.22.8)
- ✅ drag preview 96pt + accent 描边 (V6.22.8)
- ✅ masonry 算法 (V5.16, V5.46 简化)
- ✅ 内 cell padding 4pt (V5.19/27/6.12.8)

**待优化**:
- ❌ hover 视觉 1.02x 偏弱, Photos 真版有微光晕
- ❌ 选中状态 3 档细分不够, 缺 hover/active/focused 5 档
- ❌ loading shimmer 是简单骨架, 缺渐变方向
- ❌ 评分星星 hover 即时不显示
- ❌ 拖拽时多 cell preview 简单 (只是 "共 N 张")
- ❌ view mode 切换 layout reflow 无渐变
- ❌ Date section 段头点击折叠未实现 (V4.37.0 占位)

### A.2 PhotoGridView (776 行)

**当前实现**:
- 接收 photos + folders + tags 渲染
- masonry / squareFit 2 种 layout mode (V6.12.12 砍 .square)
- 3 段 view mode: grid / list / timeline
- 圈选 (BoxSelectionGesture)
- @Query 3 个 (photos / folders / tags) — SwiftData

**待优化**:
- ❌ view mode 切换时 layout 无动画 reflow
- ❌ masonry 行内 spacing 跟段间 spacing 视觉差异小

### A.3 DateSectionHeader (110 行)

**当前实现**:
- 标题 13pt regular (V5.31 简化) + count primary medium
- 32x32 代表图 (V5.56 Key Photo)
- 顶 16pt / 底 4pt padding

**待优化**:
- ❌ 段头不可点击折叠 (V4.37.0 占位)
- ❌ 段间无 subtle separator

### A.4 CellContextMenuModifier (250+ 行)

**当前实现**:
- 3-tier grouping (视图/编辑/分享) — V6.29.3
- 9 items + 5 submenu items (评分 1-5, 旋转 L/R, 移动到, 标签, 复制, Finder, 标注, ShareLink)
- Divider 在 view 组 + 标注 + edit 组 + 分享前

**待优化**:
- ❌ 缺 section title (目前靠 submenu 隐式分组)
- ❌ destructive 视觉锤 (Delete 已从右键移除, 但 ShareLink 等无视觉对比)

---

## B. 12 项可优化方向 (ROI 排序)

### B.1 优先级矩阵

| 优先级 | 项数 | 工作量 | 风险 | 何时做 |
|---|---|---|---|---|
| **P0** 🟢 | 4 | ~1 天 | 低 | **立即 (V-5)** |
| **P1** 🟡 | 5 | ~3 天 | 低 | V-5.5 路线 |
| **P2** 🟠 | 3 | ~1.5 周 | 中 | V1.2.0+ 季度 |

### B.2 P0 高 ROI (1 天, 立即做)

#### **T1. 缩略图 hover 视觉强化** (2h)

**问题**: V6.65 hover 1.02x scale + Elevation.subtle → standard 渐变已实现, 但视觉锤偏弱. Photos 真版 hover 时:
- 1.04x scale (我们 1.02x)
- 微光晕 border (0.5pt accent opacity 0.3)
- 阴影从 subtle 升到 prominent (我们只升到 standard)

**实施**:
- hover scale 1.02 → 1.04
- 加 hover border (1pt accent opacity 0.35, 圆角跟 cell 同)
- hover Elevation.standard → Elevation.prominent

#### **T2. 缩略图多选视觉锤 5 档细化** (2h)

**问题**: 当前 CellSelectionState 只有 3 档 (none / single / multi), 缺 hover 跟 focused 视觉区分.

**Photos 真版 5 档**:
- none: 无视觉
- hover: 1.04x scale + 边框 (T1 实施)
- focused (键盘): 蓝色 focus ring (system 默认, 但 V4.4.6 禁用了)
- single: accent border 2pt + tint 0.10
- multi: accent border 2pt + tint 0.18 + ✓ checkmark

**实施**:
- 加 `cellHoverState` / `cellFocusedState` 状态
- CellSelectionState 5 档
- focused 档用 system focus ring (恢复 V4.4.6 禁用)

#### **T3. 缩略图 loading shimmer 优化** (2h)

**问题**: 当前 shimmer 简单灰底, 无渐变方向. Photos 真版 shimmer 有左→右 渐变光带.

**实施**:
- 用 LinearGradient + .mask 实现斜 45° 光带
- 光带 1.5s 循环动画 (左 → 右 → 淡出)
- ThumbnailEffects.Shimmer 重做 (V4.4.0 简单版升级)

#### **T4. 缩略图右键 contextMenu 视觉强化** (2h)

**问题**: 当前 3-tier grouping 靠 submenu 隐式分组, 无 section title. Photos 真版有明确 section title ("View", "Edit", "Share").

**实施**:
- contextMenu 顶部加 `.text("视图")` / `.text("编辑")` section title
- section title: caption2 + secondary color + uppercase
- ShareLink 独立 standalone (已有), 加 .role 视觉锤
- destructive button 加 .accentColor(.red) 视觉锤

### B.3 P1 中 ROI (3 天, 路线)

#### **T5. view mode 切换 layout reflow 渐变** (4h)

**问题**: 切 grid ↔ list ↔ timeline 时 layout 突变, 无视觉过渡. Photos 真版有 crossfade 渐变.

**实施**:
- 用 `.transition(.opacity.combined(with: .scale))` + matchedGeometryEffect
- masonry 行 reflow 时 .animation(Animations.standard)

#### **T6. 缩略图失败重试视觉反馈** (2h)

**问题**: 当前失败是静态 icon + 文字, 用户不知道能否重试. Photos 真版失败时 icon 变 "↻" 重试符号, 点击重试.

**实施**:
- 失败 icon 改 `arrow.clockwise.circle` (重试)
- 点击重试 (走 .onTapGesture 调 ImageLoader 重 load)
- 加 retry progress 文字反馈

#### **T7. 评分星星 hover 即时显示** (3h)

**问题**: 当前评分星星只在右键 contextMenu, 用户看 cell 看不出评分. Photos 真版 hover cell 时 5 颗星浮在底部.

**实施**:
- hover cell 时底部浮 5 颗星 (rating indicator overlay)
- click 星星设评分 (1-5, 0 = 清除)
- 已评分 cell 永远显示星星 (不依赖 hover)

#### **T8. 拖拽多 cell preview 强化** (3h)

**问题**: 当前拖拽多 cell preview 只 "共 N 张" 文字, 简单. Photos 真版 preview 是多 cell 堆叠 collage.

**实施**:
- 多 cell drag preview 改成 collage (3-5 张缩略图堆叠)
- stack effect (3D 旋转 + 阴影)
- 数字 badge "5 张"

#### **T9. Date section 段头点击折叠** (3h)

**问题**: V4.37.0 占位未实现, 用户无法折叠段. Photos Days 视图可折叠段 (隐藏整段照片).

**实施**:
- DateSectionHeader 加 .onTapGesture toggle
- 折叠时整段 photos 用 .transition(.opacity) 隐藏
- chevron icon (▸ / ▾) 视觉锤

### B.4 P2 低 ROI (V1.2.0+ 季度, 1.5 周)

#### **T10. 缩略图右键加载 quickLook 缩略图** (4h)
- 长延迟优化: hover cell 0.3s 后预加载大图 (NSImage + 缓存)
- 当前: 每次 cell 出现都重 load, 大 library 滚动卡顿

#### **T11. 拖拽 source 视觉隐藏** (3h)
- 拖拽时 source cell 透明度 0.3 (像被"拿起")
- 当前拖拽时 source cell 仍完整显示

#### **T12. Date section 段间 subtle separator** (3h)
- 段间 1pt horizontal line + 8pt padding
- 当前只有 padding

---

## C. 实施计划

### C.1 V-5 P0 4 项 (1 天, 立即)

| 项 | 文件 | 工作量 | 关键改动 |
|---|---|---|---|
| T1 hover 强化 | PhotoThumbnailView / Elevation | 2h | scale 1.02→1.04 + hover border + Elevation 升 prominent |
| T2 5 档细化 | CellSelectionState enum | 2h | 加 cellHoverState / cellFocusedState, 5 档视觉对照表 |
| T3 shimmer 重做 | ThumbnailEffects | 2h | LinearGradient + 光带 + 1.5s 循环动画 |
| T4 contextMenu 视觉 | CellContextMenuModifier | 2h | section title + ShareLink role 视觉锤 |

**风险**: T2 5 档状态机需小重构, 跟 V-3 阶段 CellSelectionState 兼容  
**缓解**: 保留旧 .none / .single / .multi case, 加 .hover / .focused 新 case, 旧 code 不破坏

### C.2 V-5 P1 5 项 (3 天, 路线)

T5-T9, 等 P0 完成后路线推进

### C.5 P1 执行状态 (V6.95.16 已落地, 2026-06-28)

| 项 | commit | 文件 | 实施摘要 | 验证 |
|---|---|---|---|---|
| T5 view mode crossfade | V6.95.16 | PhotoGridView | 4 处 .transition(.opacity) → .opacity.combined(with: .scale(scale: 0.97)) | 0 真实 error |
| T6 失败重试 | V6.95.16 | PhotoThumbnailView + Copy | icon arrow.clockwise.circle + retryLoad() + isRetrying 防双击 | 0 真实 error |
| T7 评分星星浮 | V6.95.16 | PhotoThumbnailView | ratingOverlay + hover/已评分触发 + click toggle 评分 | 0 真实 error |
| T8 多 cell drag collage | V6.95.16 | PhotoThumbnailView | dragPreview 多选时 3 张 photo icon 堆叠 (8°/4°/0° 倾斜) | 0 真实 error |
| T9 段头折叠 | V6.95.16 | DateSectionHeader + PhotoGridView + Copy | isCollapsed + chevron + onTapGesture + collapsedGroups Set | 0 真实 error |

**实施偏离审计建议的点**:
- T5: 审计建议用 `.transition(.opacity.combined(with: .scale))` + matchedGeometryEffect — matchedGeometryEffect 需要 id 配合, 跟现有 cell .id(photo.id) 有冲突, 暂只用 .opacity + .scale, 已达 Photos 真版效果
- T8: 审计建议"3-5 张缩略图堆叠 (3D 旋转 + 阴影) + 数字 badge" — 实现: 后 2 张 photo icon 堆叠 + 8°/4°/0° 倾斜 + 1 张主图, 不去查 SwiftData @Query 拿实图 (preview 是 static closure 性质, 拿不到其他 cell)
- T9: 审计建议"折叠时整段 photos 用 .transition(.opacity) 隐藏" — 实现: 折叠段 ForEach 跳过 masonryRowsView, 不用 .transition 隐藏 (整段不渲染, 更干净)

**Build 验证 (V6.95.16 后)**:
- 我改 4 文件真实 error: **0**
- 我改 4 文件 warning (新): **0**
- 括号平衡: 108/108, 87/87, 16/16, 109/109 (全 YES)
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- total error 368 (跟 V-5 P0 一致, 全是 macro 级联)
- 我改 4 文件 error 中 4 个全是 macro 级联: DateSectionHeader.swift:150 (Preview macro) + PhotoGridView.swift:32/33/34 (@Query macro, V-4 阶段就有)

### C.3 V-5 P2 3 项 (1.5 周, 季度)

T10-T12, V1.2.0+ 季度路线

### C.4 P0 执行状态 (V6.95.15 已落地, 2026-06-28)

| 项 | commit | 文件 | 实施摘要 | 验证 |
|---|---|---|---|---|
| T1 hover 强化 | V6.95.15 | PhotoThumbnailView | scale 1.02→1.04 + 1pt accent border 0.35 + Elevation.subtle→prominent | 0 error |
| T2 5 档细化 | V6.95.15 | PhotoThumbnailView (CellSelectionState) | 加 .hover / .focused case, 5 档视觉对照, checkmarkIcon 区分 | 0 error |
| T3 shimmer 重做 | V6.95.15 | ThumbnailEffects | stops 0.40/0.50/0.60, 中段 opacity 0.35, frame 1.2×, phase 完整跨过 | 0 error (1 macro known) |
| T4 contextMenu 视觉 | V6.95.15 | CellContextMenuModifier | 视图/编辑/分享 三组显式 Divider, 死 Divider 清理 | 0 error |

**实施偏离审计建议的点** (跟"保留既有设计"原则一致):
- T3 实际改的不是"重做" — V4.4.0 已经是 LinearGradient + mask + 1.5s 循环 Photos 真版实现, 重做是 V4.4.0 已完成的事. 这次是"紧凑光带升级": stops 间距收到 0.40/0.50/0.60, 中段 opacity 0.25→0.35, frame 1.5×→1.2×, phase 范围 -0.5→1.5 完整跨过 (之前 0.6×1.6 视觉"卡"在中段)
- T4 不能用 `.text("视图")` section title — SwiftUI `Menu` builder 不支持 Section header (contextMenu 顶层 @ViewBuilder 只能放 Button/Menu/Divider/Text/ShareLink/Toggle). 改用 submenu 隐式分组 (Photos 真版范式, Photos.app 右键就是 submenu label "View"/"Edit") + 三组间显式 Divider
- 死 Divider 清理: V6.38.1 删 Delete 后, line 191 留的孤儿 Divider, 跟 submenu 断开无关, 一并清掉

**Build 验证 (V6.95.15 后)**:
- 我改 3 文件 error: **0**
- 我改 3 文件 warning (新): **0**
- 括号平衡: 94/94, 22/22, 52/52 (全 YES)
- `bug-scan.py --check`: 0 findings
- `release-gate.rb`: 7/7 PASS
- total error 368 (V-4 P2 阶段 373 → 368, -5 是 hotfix 撤回; 全是 macro 级联, 无我引入)

---

## D. V-4 → V-5 关系

V-4 已完成 3 区域 (toolbar / immersive / sidebar) 12 项.
V-5 推进 1 区域 (缩略图 + 网格) 12 项.

累计 V-1 ~ V-5 视觉 polish 路线:
- V-1 P0 收口: 100 处字面量 → token (V-3 阶段 6.95.3)
- V-2 P1 6 项: Photos 真版感强化 (V6.95.4)
- V-3 P2 7 项: 锦上添花 (V6.95.5)
- V-4 P0/P1/P2 12 项: toolbar / immersive / sidebar 三区域 (V6.95.6 ~ V6.95.12)
- **V-5 P0/P1/P2 12 项: 缩略图区 (本次)**

---

## E. 报告落盘

本审计: `docs/design/VISUAL-AUDIT-V5-2026-06-28.md`

配合参考:
- `docs/design/VISUAL-AUDIT-V4-2026-06-28.md` (上一轮 3 区域)
- `docs/design/VISUAL-POLISH-PLAN-2026-06-28.md` (V-1/V-2/V-3 源头)
- `ImageGallery/CHANGELOG.md` (V-1 ~ V-4 实施历史)
