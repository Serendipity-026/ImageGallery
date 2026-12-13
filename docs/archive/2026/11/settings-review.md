# ImageGallery 设置页 macOS 原生感评估报告

> 评估对象：`Scenes/Settings/Views/` 下全部设置页（通用 / 图库 / 查看 / 浏览器）
> 评估基线：macOS 13+ 系统设置（`Form` + `.formStyle(.grouped)`）的简洁、一致、有序
> 评估方法：静态代码审读 + 离屏渲染探针（`NSHostingView` + `CALayer.render`，深/浅色各一版）
> 结论：主体框架已回到原生分组（grouped + Section 卡片 + 系统控件），**剩余问题集中在「查看页的条件重排 / 游离提示卡片」和一批一致性细节**，无结构性返工。

---

## 一、总体结论

前几轮已把最伤原生感的两个结构性问题修掉：`.formStyle(.columns)`（label 列被最长文案撑爆、控件列挤向中部、右侧大片空白）已改 `.grouped`；浏览器页 3 条 notice 已从「裸行」挪进 `Section footer`。

但**同类问题在「查看」页仍残留一处**：一条 notice 直接挂在 Form 里、不属于任何 Section，被渲染成一个「游离的提示卡片」。加上「查看」页会随网格/列表模式切换而**整体重排分组顺序**，这两处是当前最影响「有序、稳定」观感的点。

其余问题均为一致性打磨，不涉及架构，可分批落地。

---

## 二、分维度问题清单

### 1. 信息分组

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 1.1 | **「查看」页 list 模式出现游离提示卡片**。`SettingsView+Thumbnail.swift` 第 21–24 行，`SettingsAvailabilityNotice(Copy.settingsGridOnlyNote)` 直接放在 `Form` 里、夹在 `viewerControls` 与 `thumbnailControls` 两个 Section 之间。探针实测：grouped 下它被渲染成一张**带独立卡片背景、无标题的灰色提示卡**，归属感弱，像是从分组里「掉」出来的一段。 | 把 notice 移进 `thumbnailControls` 的 `footer:`（`Section(Copy.settingsGroupThumbnails) { … } footer: { notice }`），或独立成 `Section("")` 的 footer。 | 🔴 高 | 提示文字从卡片左边缘起、跨整行，明确归属「缩略图布局」，消除游离卡片。 |
| 1.2 | **「查看」页分组顺序随网格/列表模式跳变**。同文件第 16–34 行：grid 模式为「缩略图布局→显示元素→高级性能→大图查看」，list 模式为「大图查看→提示→缩略图布局→显示元素→高级性能」。一个运行时状态驱动整页重排，破坏空间记忆。 | 固定分组顺序（缩略图布局→显示元素→高级性能→大图查看→恢复设置），list 模式用 footer 说明「仅网格生效」而非重排。 | 🔴 高 | 页面结构恒定，切换视图模式不再跳变；符合原生「固定结构 + 条件提示」范式。 |
| 1.3 | **「高级诊断」（图库）与「高级性能」（查看）命名不一致**。两个 tab 各有一个「高级」分组，语义高度重叠但命名风格分裂。 | 统一为「高级」或「高级 ××」同一词根；或评估是否合并。 | 🟡 中 | 跨 tab 信息架构一致，降低认知负担。 |

### 2. 页面结构

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 2.1 | 通用 / 图库 / 查看三页末尾各有「恢复设置」分组，文案不同但形态一致。 | 属合理设计（每 tab 独立恢复），**保持现状**，仅确保按钮样式、行结构三处完全一致。 | 🟢 低 | 三页结尾视觉锚点统一。 |

### 3. 间距与对齐

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 3.1 | **图库页两个「路径值」字体不一致**。`SettingsView+Library.swift` 第 31–32 行 `dataFolderDisplayPath()` 用 `Typography.captionMono`（等宽），第 52–53 行 `currentImportLocationDisplay` 用 `Typography.caption`（非等宽）。同页同类型「路径」两种字体。 | 统一为 `captionMono`（路径含数字/字母，等宽数字更稳）。 | 🟡 中 | 路径行视觉一致。 |
| 3.2 | 多个 `.menu` picker 宽度随内容参差（语言「简体中文」、排序「按添加日期」、缩略图「中 175pt」右边缘不齐）。 | 属原生 menu 内容自适应，**可接受**；如要严格对齐，给缩略图大小 menu 加统一 `frame(minWidth:)`。 | 🟢 低 | 可选打磨，非必需。 |

### 4. 视觉层级

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 4.1 | **所有动作按钮统一 `.controlSize(.small)`**。`SettingsView+Components+SettingRow.swift` 第 52 / 68 行。探针实测 small 高度约 regular 的 2/3，偏紧凑；macOS 系统设置页动作按钮几乎都是 regular。 | 主/次动作按钮改回默认 `.controlSize(.regular)`；若个别密集场景确需 small，单独标注而非全局。 | 🟡 中 | 按钮视觉权重与系统设置一致，主动作更醒目。 |
| 4.2 | 主次层级（primary=`borderedProminent` 蓝填充、secondary=`bordered` 灰边框）与「恢复设置」用 secondary 的取舍。 | 属正确的一主一次层级，**保持现状**。 | 🟢 低 | 无需改动。 |

### 5. 控件样式

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 5.1 | 同页混用 `.segmented`（外观、胶片带密度）与 `.menu`（语言、排序、缩略图大小）。 | segmented 用于 2–3 个互斥选项、menu 用于多选项，本身符合 macOS 规范；**保留**，但注意缩略图 5 档用 menu 需点开才见全貌，后续可评估改 `.segmented`（5 段略挤）。 | 🟢 低 | 无需立即改动，观察即可。 |
| 5.2 | 开关统一 `.toggleStyle(.switch)` + `.labelsHidden()`。 | 符合原生开关形态，**保持现状**。 | 🟢 低 | 无需改动。 |

### 6. 字体与颜色

| # | 问题点 | 建议 | 优先级 | 预期效果 |
|---|--------|------|--------|----------|
| 6.1 | **「缩略图大小」副标题文案过期**。`Copy+SettingsPage.swift` 第 34 行写「三档缩略图大小，范围 110–240 pt」，但 `ThumbnailDensity` 实为 5 档（110/142/175/207/240）。 | 改为「五档缩略图大小，范围 110–240 pt」。**可直接落地**。 | 🟡 中 | 文案与实际一致，消除误导。 |
| 6.2 | **`viewerControls` 内联本地化，不走 Copy 体系**。`SettingsView+Thumbnail.swift` 第 152–190 行用 `String(localized:defaultValue:)`，其余全部走 `Copy.xxx`。 | 迁移到 `Copy` 枚举（如 `Copy.settingsViewerFilmstripVisibilityTitle`）。 | 🟡 中 | 文案管理统一，避免本地化遗漏。 |
| 6.3 | 字体 token 全部走 `Typography` 语义字体（body/caption/captionMono/caption2），颜色走 `Surface` 语义色。 | 符合项目约定，**保持现状**。 | 🟢 低 | 无需改动。 |
| 6.4 | 缩略图大小菜单项显示 `142pt / 175pt` 技术单位。 | 普通用户无感于 pt；可改纯档位名（小/中/大）或去掉单位。属可选打磨。 | 🟢 低 | 信息更面向用户。 |

### 7. 深浅色适配

| 结论 | 依据 |
|------|------|
| **已达标，无需改动** | 状态色全部用系统语义色（`Color(nsColor: .systemGreen)` / `.systemOrange`），文字走 `Surface.textPrimary/secondary/tertiary = Color.primary/.secondary/NSColor.tertiaryLabelColor`，卡片背景由 `.grouped` 让 AppKit 负责。探针深/浅两版渲染均正常，无硬编码 RGB。 |

### 8. 交互反馈

| 结论 | 依据 |
|------|------|
| **已达标，无需改动** | 重置完成走 `ToastView`（2.5s 自动消失 + `Animations.resolved` 适配 reduce motion）；动作按钮为系统 Button 自带 hover/focus 态；picker 变更即时生效、语言「下次启动生效」均在副标题说明。 |

---

## 三、建议执行顺序

1. **第一批（低风险、立即可做）**：1.1 游离提示卡片 → footer；6.1 文案「三档」→「五档」；3.1 路径字体统一。
2. **第二批（中等、需微调）**：1.2 固定分组顺序（去条件重排）；4.1 按钮尺寸改 regular；1.3 高级分组命名统一；6.2 内联本地化迁 Copy。
3. **第三批（可选项、按需）**：3.2 / 5.1 / 6.4 等打磨项。

> 说明：1.2 固定分组顺序会牵动 `SettingsControlAvailability` 的判断逻辑与对应测试断言，改动前建议单独确认；其余项均为局部修改。
