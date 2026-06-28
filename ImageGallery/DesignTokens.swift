//
//  DesignTokens.swift
//  ImageGallery
//
//  设计 Token：集中管理颜色、间距、圆角、动画、阴影、字体。
//  整个 App 的视觉风格统一从这里引用。
//
//  V3.1 升级：Photos.app 极简风格（Direction A）。
//  - 新增 Surface（语义化表面色，自适应暗色）
//  - 新增 Elevation（微妙阴影系统）
//  - 新增 Typography（语义化字体层级）
//  - Palette 保留为兼容层，内部重定向到 Surface
//

import SwiftUI
import AppKit

// MARK: - 间距系统（4 的倍数）

enum Spacing {
    static let xxs: CGFloat = 2     // V6.40: 极紧 — icon 描边 inset / checkmark 背景
    static let xs: CGFloat = 4      // 紧凑：chip 内边距
    static let sm: CGFloat = 8      // 小：元素间
    static let md: CGFloat = 12     // 中：组件内（默认）
    static let lg: CGFloat = 16     // 大：组件间
    static let xl: CGFloat = 20     // 特大：区域间
    static let xxl: CGFloat = 24    // 超大：主区域分隔

    // V6.40 (Polish): 行间距语义别名 — 已有 6 个数值 token, 但代码里用哪个
    //   取决于视觉意图. rowTight / rowNormal / rowLoose 让 "行间距" 语义清晰化:
    //   - rowTight (8pt)  = sidebar row / chip 内边距 / cell 内元素间距
    //   - rowNormal (16pt) = settings section 间 / detail panel section 间
    //   - rowLoose (24pt) = view mode 切换间 / 主区域分隔
    //   数值上跟 sm / lg / xxl 一一对应, 纯命名升级 — 后续 review 改起来方便
    static let rowTight: CGFloat = sm
    static let rowNormal: CGFloat = lg
    static let rowLoose: CGFloat = xxl

    // V6.95.3 (visual V-1.0): 6pt 半档 — 介于 xs (4) 和 sm (8) 之间
    //   Photos.app chip 间距 / FlowLayout item 间距 / Settings 短 label 间距都用 6pt
    //   之前 5 处用字面量 spacing: 6 (ActiveFiltersBar HStack / DetailView FlowLayout 等)
    static let xsPlus: CGFloat = 6

    // V6.57 (Polish): 3 个新场景化 token 收口 — 跟 rowTight/Normal/Loose 同思路,
    //   数值上跟现有 6 个对应, 纯命名升级, 让"间距意图"代替"数值":
    //   - cardPadding (12pt)  = md — Card 类视图内边距 (PhotosSettingRow / detailCard /
    //     operationsCard / ToastView / popover 容器内 padding)
    //   - sectionGap (16pt)   = lg — section 之间间距 (SettingsView VStack spacing /
    //     DetailView V6.52 spacing.lg / Sidebar section header 间距)
    //   - toolbarPadding (8pt) = sm — toolbar item 之间 padding (ContextualSelectionBar /
    //     ActiveFiltersBar chip 间距 / keyboard shortcut group 间距)
    static let cardPadding: CGFloat = md
    static let sectionGap: CGFloat = lg
    static let toolbarPadding: CGFloat = sm
}

// MARK: - 圆角系统

enum Radius {
    static let sm: CGFloat = 6      // 小：输入框、按钮
    static let md: CGFloat = 8      // 中：卡片
    static let lg: CGFloat = 12     // 大：大卡片、tag chip

    /// V4.4.0 NEW: 缩略图 cell 专用——统一所有缩略图相关圆角
    /// 之前 cell 外层 cornerRadius 6 vs selectionOverlay/加载占位/多选蒙层
    /// 用 Radius.md (8pt) 不一致 → 选中边框 8pt 罩在 6pt cell 上漏 1pt 白边
    /// 现在所有缩略图相关 RoundedRectangle 统一引用 Radius.thumb
    /// V5.27: 6pt → 3pt——macOS Photos / Finder thumbnail 标准
    ///   - 6pt 偏大，让 cell "卡片" 感强 (iOS Photos 风格)
    ///   - 3pt 更 "原生"，不抢图
    ///   - 一处改全局一致：cell image clip / loading shimmer / failure placeholder / selection overlay
    /// V5.28: 3pt → 0pt——严格直角 (Photos.app Library 实际无圆角)
    ///   - macOS Photos.app Library cell 是 0 圆角 (严格直角)
    ///   - V5.26 1.5pt border + V5.27 3pt 圆角都是 Photos 痕迹
    /// V5.39.1: 0pt → 8pt——selection 框正方形 bug 修复 + 统一 square/masonry 圆角
    ///   - 0pt 让 cell/image clip/selection 全部退化为直角正方形
    ///   - 用户反馈"选中图片的框是正方形的, 不是选中整个缩略图"
    ///   - 4pt 圆角在 200pt cell 上太微妙 (2%), 6pt 仍读作"接近正方形"
    ///   - 8pt 圆角: square 模式 1:1 cell 也明显带圆角 (4%), masonry 模式 cell 形状变化时
    ///     圆角视觉一致, 不再有"square 无圆角 / masonry 有圆角"的割裂感
    ///   - 8pt 仍在 macOS Photos / Finder 缩略图圆角范围 (4-8pt) 内
    static let thumb: CGFloat = 8
    /// V6.12: SettingsView About 页 app icon 圆角 (Q13)
    ///   - 48x48 app icon 用 10pt 圆角 (21% 比例) — 比 Radius.lg (12) 略小, 视觉更"紧致"
    ///   - 与 Radius.lg/md 区别: 介于两者之间, 专用于 macOS app icon 风格 (Photos.app 偏好设置风格)
    static let appIcon: CGFloat = 10

    /// V6.63 (P5.2): 微圆角——最小档, 用于 chip / tag / 紧凑边框
    ///   4pt 是 macOS Photos / Finder 缩略图圆角下限 (3-4pt), 视觉上"接近直角但有柔和过渡"
    ///   替换 KeyboardShortcutsSheet / ImmersivePhotoView / OnboardingView 3 处字面量 cornerRadius: 4
    static let xs: CGFloat = 4

    // V6.95.4 (visual V-2.0): 浮层圆角三档 — Photos.app 浮层体系
    //   - popover (8pt): macOS 标准 popover 圆角 (跟 NSPopover 系统一致)
    //   - sheet (10pt): SwiftUI sheet 圆角 (Photos 真版 Settings 用 8-10pt)
    //   - floating (12pt): 浮在主内容上的 chrome (toast / immersive overlay)
    //   之前 cornerRadius: 8/10/12 字面量 12+ 处散落, 改 token 统一
    static let popover: CGFloat = 8
    static let sheet: CGFloat = 10
    static let floating: CGFloat = 12
}

// MARK: - 表面色（V3.1 NEW：Photos.app 风格语义化）
//
// 设计原则：
// - 用 NSColor 系统色，自动适配浅色/暗色
// - 用 primary.opacity 而非 gray.opacity，让文字/分隔线在两种模式下都自然
// - 透明度数字小（0.04-0.16），让 UI 安静地"退后"

enum Surface {
    // ─── 画布层级（从底到顶） ───
    static let canvas = Color(NSColor.windowBackgroundColor)
    static let panel = Color(NSColor.controlBackgroundColor)
    static let elevated = Color(NSColor.controlBackgroundColor)

    // ─── 交互态 ───
    /// hover 时的微妙高亮（两种模式下都自然）
    /// macOS 原生 hover 高亮约 0.06–0.08 opacity——0.04 太微妙，提升可见度
    static let hover = Color.primary.opacity(0.06)
    /// 选中态的浅 accent 背景 (light mode default)
    /// V4.6.0: 0.10 → 0.12——sidebar active row 视觉锤（"胶囊"效果更明确）
    /// light 模式选中态 0.12→0.15——更接近 macOS 原生选中视觉重量
    static let selectedLight = Color.accentColor.opacity(0.15)
    /// V6.32.1: dark mode 选中态 — 0.18 (比 light 0.12 更醒目, Photos.app 暗色用 ~0.20)
    ///   浅色 0.12 在暗色下视觉对比不够 (accent 在暗色下更亮, 但 0.12 opacity 仍偏弱)
    /// dark 模式选中态 0.18→0.22——暗色下选中更醒目
    static let selectedDark = Color.accentColor.opacity(0.22)
    /// 选中态 — V6.32.1 加 colorScheme 参数 (light/dark opacity 不同)
    ///   调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func selected(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedDark : selectedLight
    }
    /// 多选/强选中态 (light)
    /// 多选/强选中态 (light) — 与 selectedLight (0.15) 保持 0.03 差值
    static let selectedStrongLight = Color.accentColor.opacity(0.18)
    /// V6.32.1: dark mode 强选中态 — 0.22
    /// 多选/强选中态 (dark) — 与 selectedDark (0.22) 保持 0.04 差值
    static let selectedStrongDark = Color.accentColor.opacity(0.26)
    /// 多选/强选中态 — V6.32.1 加 colorScheme 参数
    static func selectedStrong(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? selectedStrongDark : selectedStrongLight
    }
    /// V6.95.3 (visual V-1.1): drop target 强 accent 背景 — Photos.app drag 高亮风格
    ///   介于 selectedStrong (0.18/0.22) 跟 accentEmphasis (0.6) 之间, 表达"即将落入"
    ///   0.28 light / 0.32 dark — 跟 V3.6.36 旧值 0.28 平滑过渡, 暗色下略增强
    static let dropTargetLight = Color.accentColor.opacity(0.28)
    static let dropTargetDark = Color.accentColor.opacity(0.32)
    static func dropTarget(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? dropTargetDark : dropTargetLight
    }
    /// V6.12: 半饱和 accent——空状态 icon / 拖拽预览描边 (Q12)
    ///   - 0.6 opacity 让 accent 在装饰性场景"说话"但不抢戏
    ///   - 比 selected (0.12) / selectedStrong (0.16) 强得多, 但仍低于 1.0 全饱和
    ///   - 用法: PhotoGridEmptyState iconColor, PhotoThumbnailView 拖拽预览 strokeBorder
    static let accentEmphasis = Color.accentColor.opacity(0.6)

    // ─── 分隔线 ───
    /// V6.95.5 (visual V-3 P2-2): 暗色下可见 — Color.primary.opacity(0.10)
    ///   之前用 NSColor.separatorColor 系统色, 暗色下偏弱 (系统色约 0.06 opacity)
    ///   改 0.10 opacity 跨 light/dark 一致可见 — Photos.app Sonoma+ 真版风格
    ///   0.10 是 macOS 真版 separator 标准 (light 8-12% / dark 10-15% 区间)
    static let separator = Color.primary.opacity(0.10)
    /// 强调分隔线 — 比 separator 强 50%, 适用于 sidebar 顶部底部 / drag handle 加重等场景
    static let separatorStrong = Color.primary.opacity(0.15)

    // ─── 文本层级 ───
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.7)——系统色自动适配暗色
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    // ─── 状态色 ───
    static let favorite = Color.yellow
    static let destructive = Color.red
    static let success = Color.green
    // V6.40 (Polish): 警告色 — 回收站 badge / drop target 高亮
    //   之前散落 Color.orange (PhotoThumbnailView trash badge / SidebarView drop target)
    //   token 化确保暗色下色彩统一 (Photos.app 暗色用稍深橙)
    static let warningOrange = Color.orange
    /// 评分已点亮色 (rating stars 实心)
    ///   之前 DetailView.swift:631 用 Color.yellow 字面量
    ///   favorite 跟 rating 是同一语义 (评分 ≥ 1 = "感兴趣"), 但语义不同 token 命名更清晰
    ///   实际值一样 (都是 Color.yellow), 区分命名便于未来差异化调整
    static let ratingFilled = Color.yellow
    /// V6.54 NEW: 评分未点亮色 (rating stars 空心)
    ///   之前 RatingStarsView.swift:610 写 Color.secondary.opacity(0.5) (light) / 0.65 (dark)
    ///   收口到 token, 跟 ratingFilled 对仗, 未来统一调整 (例如改 .secondary.opacity(0.4) 全局生效)
    static let ratingUnfilledLight = Color.secondary.opacity(0.5)
    static let ratingUnfilledDark = Color.secondary.opacity(0.65)
    /// V6.54 NEW: colorScheme-aware 未点亮色 — 调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func ratingUnfilled(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? ratingUnfilledDark : ratingUnfilledLight
    }

    // ─── 卡片 ───
    static let cardBackground = Color(NSColor.controlBackgroundColor)
    // V3.6.14: 暗色下用 NSColor.separatorColor 系统色（自动适配亮/暗）
    static let cardBorder = Color(nsColor: .separatorColor)

    // ─── 工具栏专用（V3.1 Phase 1.5） ───
    /// 工具栏内分组背景（segments、菜单、搜索）
    /// 比 .hover 略深（0.04 → 0.06），让分组在工具栏上更可见
    static let toolbarControl = Color.primary.opacity(0.06)
}

// MARK: - 阴影（V3.1 NEW：微妙阴影系统）
//
// 4 个标准层级。取代直接 .shadow() 调用。
// V3.6.14 暗色适配：shadow 改用 NSColor.shadowColor 系统色 + 不同 alpha
// （之前 .black.opacity 暗色下几乎不可见）

struct ElevationStyle {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

enum Elevation {
    /// 极轻：缩略图、按钮的 resting 状态
    /// V3.6.14: 暗色下用更高 alpha（0.10）让阴影可见
    static let subtle  = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.08), radius: 2,  x: 0, y: 1)
    /// V6.65 (Wave 2): 标准——浮层 card / 选中态 thumbnail
    ///   介于 subtle (resting) 和 prominent (popover) 之间, Photos 真版选中态 hover
    static let standard = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.12), radius: 4,  x: 0, y: 2)
    /// V6.65 (Wave 2): 强：hover 状态的缩略图 (原 strong, 改 prominent 更准确表达 hover lift)
    ///   替代 V3.6.14 strong——现在 prominent 用于 hover, elevated 用于浮层
    static let prominent = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.16), radius: 8, x: 0, y: 3)
    /// V6.65 (Wave 2): 极高：popover / sheet 浮层
    ///   Photos 真版 popover 阴影——比 prominent 更深 + 更远 y offset
    ///   适用: NSPopover / SwiftUI sheet / context menu
    static let elevated = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.20), radius: 12, x: 0, y: 4)
    /// V6.65 (Wave 2): 兼容——保留 strong alias 指向 elevated 防 regression
    ///   之前 V3.6.14 strong = 0.20/12pt → 现在 elevated 同值. 老调用点不破坏
    static let strong = elevated

    /// V6.95.4 (visual V-2.3): 拖拽预览强阴影 — 0.30/8pt/3
    ///   0.30 比 prominent (0.16) 强 1.87x, 表达"被拿起"破坏性视觉锤
    ///   radius 跟 y 跟 prominent 同步, 只需 color opacity 不同
    static let dragging = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.30), radius: 8, x: 0, y: 3)

    /// V6.95.35 (批 2 P1-2): 浮层极轻阴影 — 0.04/2pt/0
    ///   Photos 真版 immersive inspector 浮层阴影: 极轻 ambient, 几乎不可察
    ///   比 subtle (0.08) 弱 2x, 表达 "系统组件" 而非 "贴图" 的视觉语言
    ///   适用: ImmersivePhotoView 右侧 inspector 浮层, 跟 system material 联动
    static let floating = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.04), radius: 2,  x: 0, y: 0)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 (light) — 0.15/8pt/3
    ///   0.15 比 subtle (0.08) 强 1.87x, 表达 toast "浮出" 视觉锤
    ///   radius 跟 standard 同步, 只需 color opacity + y 偏移不同
    static let toastLight = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.15), radius: 8, x: 0, y: 3)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 (dark) — 0.40/12pt/3
    ///   dark mode 阴影需更深 (跟 ToastView V6.95.25 dark mode 调 sutil 同源)
    ///   0.40 是全代码库最深阴影 (比 elevated 0.20 强 2x), 表达 dark mode toast 视觉锤
    static let toastDark = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.40), radius: 12, x: 0, y: 3)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 — colorScheme-aware
    ///   跟 Surface.selected(for: ColorScheme) / ratingUnfilled(for:) 同款双值族模式
    ///   调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func toast(for colorScheme: ColorScheme) -> ElevationStyle {
        colorScheme == .dark ? toastDark : toastLight
    }
}

// MARK: - 字体（V3.1 NEW：语义化字体层级）
//
// 设计原则：
// - 标题用 .rounded（SF Pro Rounded），更友好亲切
// - 数字用 .monospacedDigit()，宽度稳定不抖
// - V5.45: 按"场景"扩展 token（不按"权重"）——保证每个视觉场景都有专用 token
//   之前 7 个 token 太通用, 实际场景里 11+ 处写死 .system(size: ...) 散落
//   增 6 个场景化 token 后, 13 个 token 全覆盖 codebase 所有字号

enum Typography {
    /// V6.33.2: 二级标题（多选计数等，比 title 略大）— semantic font
    ///   Font.title macOS 14+ 默认 22pt medium, 跟 V6.33.1 之前 22pt medium 一致
    ///   支持 .dynamicTypeSize (V6.33.1 FontScale 注入) — 选 舒适/超大 时自动放大
    static let title2 = Font.title.weight(.medium)
    /// 面板标题（详情面板、设置面板）— semantic font
    ///   Font.title2 默认 17pt semibold — 之前 20pt, 略小但支持 Dynamic Type
    ///   .rounded design 通过 .design(.rounded) 保持 (如果 SwiftUI 提供)
    static let title = Font.title2.weight(.semibold)
    /// 章节小标题 — semantic font
    ///   Font.headline 默认 13pt semibold — 之前 15pt, 略小
    static let headline = Font.headline
    /// 正文 — semantic font
    ///   Font.body 默认 13pt — 跟 V6.33.1 之前 13pt 一致
    static let body = Font.body
    /// 辅助说明 — semantic font
    ///   Font.caption 默认 11pt — 跟 V6.33.1 之前 11pt 一致
    static let caption = Font.caption
    /// 数字/计数（等宽）— semantic font + monospacedDigit
    static let captionMono = Font.caption.monospacedDigit()

    // V6.95.3 (visual V-1.0): 补 5 个 semantic font token — 收口 51 处字面量
    //   之前 .font(.subheadline) / .callout / .title3 / .caption2 / .largeTitle 全走字面量
    //   现在统一到 Typography.* 收口, 改一处全 app 同步
    /// macOS subheadline 默认 12pt regular — FilterPanelView / BatchRenameSheet 等用
    static let subheadline = Font.subheadline
    /// macOS callout 默认 12pt regular — SettingsView 描述 / ToastView 文本用
    static let callout = Font.callout
    /// macOS title3 默认 20pt regular — Settings 顶部 title 备用
    static let title3 = Font.title3
    /// macOS caption2 默认 11pt regular — 进度百分比 / 小 badge 用
    static let caption2 = Font.caption2
    /// macOS largeTitle 默认 26pt regular — 大标题备用
    static let largeTitle = Font.largeTitle
    /// V6.95.4 (visual V-2.5): 12pt 半档 — 介于 caption (11pt) 跟 body (13pt) 之间
    ///   toolbar 进度百分比 / 缩略图 hint / Settings row 描述
    ///   11pt 在 toolbar 偏小, 13pt 偏大, 12pt 是 macOS 真版 Photos 进度文字尺寸
    static let captionPlus = Font.system(size: 12)
    /// 空状态大图标（详情面板 Empty/MultiSelect 的大号 SF Symbol）
    ///   60pt 是装饰性 icon size, 不响应 Dynamic Type (图标不缩放)
    static let emptyStateIcon = Font.system(size: 60, weight: .light)

    // V5.45: 按场景扩展 6 个新 token——之前散落写死 11 处 .system(size: ...) 统一收纳

    /// V5.45 NEW: 整页空态 icon——比 emptyStateIcon 大 1.33x
    ///   - MainSplitView 整 sidebar 空 / ImmersivePhotoView 沉浸式空
    ///   - 区别于 emptyStateIcon (60pt) 卡片内空态——80pt 视觉上"整页都没东西"
    static let emptyStateIconLarge = Font.system(size: 80, weight: .light)

    /// V5.45 NEW: 沉浸式大数字 (ImmersivePhotoView "1 / 5" 计数)
    ///   - 等宽数字——翻页时不抖
    ///   - 44pt 是 Photos.app QuickLook 风格的大数字
    static let immersiveCount = Font.system(size: 44).monospacedDigit()

    /// V6.78: 年份大标题 — semantic font
    ///   Photos.app "Years" 视图风格 — 年份是最大视觉锤
    ///   V6.45 之前 .system(size: 34) 硬编码不响应 Dynamic Type
    ///   改 .largeTitle.weight(.bold).monospacedDigit() — .largeTitle 是 macOS 大标题 (28pt)
    ///   + bold + 等宽数字 (翻页时不抖), 自动响应 Dynamic Type
    static let yearTitle = Font.largeTitle.weight(.bold).monospacedDigit()

    /// V5.45 NEW: 详情面板小标签 (DetailView "标签"/"删除" 等字段标题)
    ///   - 比 caption (11pt) 大 1pt + bold——视觉层级清晰
    /// V6.33.3: semantic font — .caption.weight(.bold) (11pt bold 替代 12pt bold)
    static let detailLabel = Font.caption.weight(.bold)

    /// V5.45 NEW: 日期 caption (cell 下方拍摄日期, masonry 模式)
    ///   - 同 body 13pt 但 weight: regular——cell 内信息"次要"层级
    /// V6.33.3: semantic font — .body (跟 body 同 size, 自动响应 Dynamic Type)
    static let dateCaption = Font.body

    /// V5.45 NEW: 详情面板计数 (DetailView "1 / 5" 切换计数)
    ///   - 同 title2 (22pt) 但 weight: medium——大但比 title 略轻
    /// V6.33.3: semantic font — .title2 (22pt macOS 默认), 跟 Typography.title2 一致
    static let detailCount = Font.title2

    /// V6.12: 沉浸式视图索引计数 (ImmersivePhotoView "1 / 5") (Q11)
    ///   - 20pt (title3) + monospacedDigit()——翻页时数字宽度不抖
    ///   - 区别于 immersiveCount (44pt) 的"翻页箭头"图标——这里专用于小一号索引数字
    /// V6.33.3: semantic font — .title2.monospacedDigit() (22pt, 略大但响应 Dynamic Type)
    static let immersiveIndexMono = Font.title2.monospacedDigit()

    /// V6.12: SettingsView 缩略图大小 slider 实时预览图标 (Q13)
    ///   - 100pt SF Symbol "photo" + scaleEffect 0.3..1.0 模拟缩略图大小
    ///   - 跟 emptyStateIconLarge (80) / emptyStateIcon (60) 同族但更大, 专用于"预览整张图"的场景
    static let thumbnailPreview = Font.system(size: 100)

    // V6.40 (Polish): 装饰性 icon + form title — 之前 4 处 .system(size: ...) 字面量
    /// Onboarding 3-card 主图标 — 比 emptyStateIcon (60) 略大
    ///   64pt 是 macOS Sonoma+ ContentUnavailableView 默认 hero icon size
    static let heroIcon = Font.system(size: 64, weight: .light)
    /// Section 顶部装饰 icon (MarqueeHintView / SmartFolderCreateSheet 等)
    ///   32pt 介于 icon (13-15) 和 hero (64) 之间, 视觉层级清晰
    static let sectionIcon = Font.system(size: 32, weight: .light)
    /// Form/sheet 标题 (SmartFolderCreateSheet "新建智能文件夹" 等)
    ///   用 .title2（22pt macOS 默认）替代写死的 20pt——响应 Dynamic Type
    static let formTitle = Font.title2
    /// Monospaced body — 文件名预览 (BatchRenameSheet) 等需要等宽的场景
    ///   跟 captionMono 区别: captionMono 是 11pt 等宽数字, bodyMono 是 13pt 等宽文字
    static let bodyMono = Font.system(.body, design: .monospaced)

/// V6.78: 侧边栏 section header (SidebarView "LIBRARY" / "SMART FOLDERS" 等分类标题)
    ///   V6.40 之前 .system(size: 13, weight: .semibold) 硬编码不响应 Dynamic Type
    ///   V6.95: 改 .caption2.weight(.semibold) (11pt + semibold) + 调用处 .textCase(.uppercase).tracking(0.8)
    ///   Photos 真版 sidebar section header 风格 — 11pt semibold uppercase + 字间距 0.8pt
    ///   字号更小 + 全大写 + tracking 让 section 跟 row 视觉层级清晰拉开
    ///   保留 .weight(.semibold) — uppercase + tracking 在 view 层修饰 (font 类型限制)
    static let sidebarSectionHeader = Font.caption2.weight(.semibold)

    /// V6.78: 侧边栏 count 数字 (SidebarView "5 张" / "12 个" 等分类计数)
    ///   V6.95: 改 .caption (12pt regular) — 跟新 section header 11pt 形成 1pt 字号差
    ///   V6.40 之前 .system(size: 13) 硬编码不响应 Dynamic Type
    ///   改 .footnote → .caption (V6.95) — macOS caption (12pt) 默认 regular, 自动响应 Dynamic Type
    ///   调用处 .formatted(.number) 千分位 (V6.95 D)
    static let sidebarCount = Font.caption

    /// V6.78: Toolbar badge 数字 (V6.73 ⓘ 红点 / filter active badge 等)
    ///   V6.73 之前 .system(size: 10) 硬编码不响应 Dynamic Type
    ///   改 .caption2 — macOS caption2 (11pt) 默认 regular, 自动响应 Dynamic Type
    ///   跟 Photos 真版 toolbar badge 风格对齐
    static let badge = Font.caption2

    /// V6.78: Sidebar row icon (SidebarRow SF Symbol icon)
    ///   V5.45 之前 .system(size: SidebarStyle.iconSize) 硬编码不响应 Dynamic Type
    ///   改 .body — macOS body (13pt) 默认 regular, 自动响应 Dynamic Type
    static let sidebarIcon = Font.body

    /// V6.63 (P5.1) + V6.95.19 (V-6 P0 T4): EmptyStateView 圆形 backdrop 内 icon (V6.61 polish 加)
    ///   48pt + light weight — 在 100pt 圆形内居中, Photos.app Sonoma+ 风格空状态视觉锤
    ///   V6.95.19: 56→48 (跟圆形 120→100 同步缩)
    ///   之前 56/120 偏大, 紧贴 panel 边缘时显"撑满"; 现在 48/100 更 sutil
    ///   跟 heroIcon (64) 同族但更紧凑 (跟圆形 backdrop 大小匹配)
    static let heroBackdropIcon = Font.system(size: 48, weight: .light)

    // V6.95.30 (polish P0-3 残部): ImmersivePhotoView chrome 浮层 5 个新 token
    //   之前 6 处 .font(.system(size:N, weight:.X)) 字面量散落 chrome 文字/icon
    //   polish plan P0-3 原文: '保留几个例外: ... token 未覆盖的, 加新 token'
    //   这 5 个是 chrome 浮层专用, 跟 main UI 字号体系区分, 跟 immersiveCount (44pt) / immersiveIndexMono (22pt) 同族

    /// chrome 浮层文件名 (ImmersivePhotoView 顶部 filename preview)
    ///   13pt regular — 跟 .body 同 size, 但 weight 明确 regular (避免 bold 误用)
    static let chromeFileName = Font.system(size: 13, weight: .regular)

    /// chrome 浮层 close icon (ImmersivePhotoView 顶部 xmark)
    ///   12pt semibold — xmark 9pt 偏小, 12pt 是 Photos 真版 chrome close icon
    ///   semibold 视觉锤强, 跟 24pt hover 背景配 (LayoutMetrics.iconMd)
    static let chromeCloseIcon = Font.system(size: 12, weight: .semibold)

    /// chrome 浮层 chevron (ImmersivePhotoView 底部 prev/next 翻页)
    ///   14pt semibold — 跟 chrome 28pt hover 背景 (LayoutMetrics.iconLg) 配
    ///   12pt 偏小, 18pt 偏大, 14pt 是 macOS Photos 翻页 chevron 实际尺寸
    static let chromeChevron = Font.system(size: 14, weight: .semibold)

    /// chrome 浮层索引 (ImmersivePhotoView '1 / 5' 计数)
    ///   13pt semibold + rounded + monospacedDigit — 翻页时数字宽度不抖
    ///   跟 immersiveIndexMono (22pt) / immersiveCount (44pt) 同族, 13pt 居中 (chrome 小号)
    static let chromeIndex = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()

    /// chrome 浮层大岛 button icon (ImmersivePhotoView 56x56 浮岛 button)
    ///   18pt semibold — 跟 56x56 浮岛 (Photos 真版) 配
    ///   16pt 偏小, 20pt 偏大, 18pt 是 Photos 真版 56pt button icon 实际尺寸
    static let chromeIslandIcon = Font.system(size: 18, weight: .semibold)

    /// 段头折叠 chevron (DateSectionHeader 12x12 折叠按钮)
    ///   9pt semibold — 段头最小视觉元素, 不抢 label/count 视觉权重
    ///   跟 section header 11pt semibold (sidebarSectionHeader) 形成 2pt 字号差, 视觉层级清晰
    static let sectionChevron = Font.system(size: 9, weight: .semibold)
}

// MARK: - V6.63 (P5.2): Icon names — 高频 SF Symbol 字面量收口
//
// 设计原则：
// - 集中所有跨文件复用 SF Symbol 字符串（频率 >= 3 的高频 token）
// - 频率 < 3 的保留字面量 (低频 token 收口 ROI 低)
// - 用 static let 而非 enum case (类型 String, 直接作 systemImage/systemName 参数)
//
// 6 个高频 SF Symbol (frequency >= 3)：
//   folder / trash / tag / square.and.arrow.down / xmark.circle / square.and.arrow.up
//
enum IconNames {
    /// SF Symbol "folder" — 8+ 处 (ActiveFiltersBar/SidebarView/DetailView 等)
    static let folder = "folder"
    /// SF Symbol "trash" — 5+ 处 (DetailView/ContextualSelectionBar 等)
    static let trash = "trash"
    /// SF Symbol "tag" — 5+ 处 (SidebarView/ActiveFiltersBar 等)
    static let tag = "tag"
    /// SF Symbol "square.and.arrow.down" — 5+ 处 (SettingsView/ImportButton 等)
    static let squareAndArrowDown = "square.and.arrow.down"
    /// SF Symbol "xmark.circle" — 4+ 处 (EmptyStateView/ToastView 等)
    static let xmarkCircle = "xmark.circle"
    /// SF Symbol "square.and.arrow.up" — 4+ 处 (ShareButton/Export 等)
    static let squareAndArrowUp = "square.and.arrow.up"
    /// SF Symbol "checkmark" — 3+ 处 (ToastView/OnboardingView 等)
    static let checkmark = "checkmark"
    /// SF Symbol "arrow.clockwise" — 3+ 处 (DetailPane 重试/Retry 等)
    static let arrowClockwise = "arrow.clockwise"
    /// SF Symbol "plus.circle" — 3+ 处 (SidebarView 新建按钮)
    static let plusCircle = "plus.circle"
    /// SF Symbol "sparkles" — 2+ 处 (SidebarView 智能文件夹)
    static let sparkles = "sparkles"
    /// SF Symbol "photo" — 6+ 处 (EmptyStateView/ToastView)
    static let photo = "photo"
    /// SF Symbol "xmark.circle.fill" — 4+ 处 (ToastView error)
    static let xmarkCircleFill = "xmark.circle.fill"
    /// SF Symbol "checkmark.circle.fill" — 5+ 处 (ToastView success)
    static let checkmarkCircleFill = "checkmark.circle.fill"
    /// SF Symbol "exclamationmark.triangle" — 3+ 处 (EmptyStateView warning)
    static let exclamationmarkTriangle = "exclamationmark.triangle"
}

// MARK: - V6.95.4 (visual V-2.6): LayoutMetrics — 视图局部尺寸字面量收口
//
// 用途: 收口 view 内部 .frame(width: N, height: N) 字面量
// 范围: 4 类 (icon 尺寸 / button 尺寸 / 缩略图拖拽预览尺寸 / 视图列宽)
//
// 设计原则 (跟 SheetMetrics / Spacing 一致):
//   - 高频字面量 (跨 3+ 文件) 才收 token, 单文件用 1 次保留字面量
//   - 跟 Photos.app 真版尺寸对齐 (16/20/24/28 + 28/32/36/44 button + 96 thumb drag)

enum LayoutMetrics {
    // MARK: - SF Symbol / Icon 尺寸 (4 档)
    /// 16pt — tag chip 内 / 列表行 icon (小)
    static let iconXs: CGFloat = 16
    /// 20pt — toolbar / row 副 icon (中)
    static let iconSm: CGFloat = 20
    /// 24pt — toolbar 主 icon / Settings row 标题 icon (大)
    static let iconMd: CGFloat = 24
    /// 28pt — immersive chrome button / 浮层大 icon (特大)
    static let iconLg: CGFloat = 28

    // MARK: - Button 尺寸 (3 档)
    /// 28pt — toolbar button (Photos 真版 toolbar 高度)
    static let buttonSm: CGFloat = 28
    /// 32pt — standard button (Photos 真版 button 默认)
    static let buttonMd: CGFloat = 32
    /// 44pt — 大 button (Photos 真版 toolbar slider track / immersive chrome 翻页按钮)
    static let buttonLg: CGFloat = 44

    // MARK: - 缩略图拖拽预览 (V3.7.2 起)
    /// 96pt — drag preview 缩略图尺寸 (PhotoThumbnailView dragPreview)
    static let thumbDrag: CGFloat = 96

    // MARK: - 视图列宽 (跟 SheetMetrics 互补)
    /// 140pt — view popover / sort popover 宽度
    static let popoverNarrow: CGFloat = 140
    /// 200pt — sort popover 完整宽度
    static let popoverMedium: CGFloat = 200

    // MARK: - V6.95.6 (visual V-4 T3): Toolbar 专用尺寸
    /// 2026-06-29 P0 toolbar polish: 17pt → 15pt
    ///   Photos.app Sonoma+ 系统 toolbar 严格 15pt SF Symbol (NSToolbar standardSize)
    ///   17pt 偏大, 跟系统 NSToolbar 视觉不对齐
    ///   7 个 toolbar button 仍显式用 .font(.system(size: LayoutMetrics.toolbarIcon))
    static let toolbarIcon: CGFloat = 15
    /// 2026-06-29 P0 toolbar polish: 29pt → 28pt
    ///   macOS NSToolbar standardItemHeight 严格 28pt (Photos 真版)
    ///   15pt icon + (28-15)/2 = 6.5pt 上下 padding (SwiftUI 取整 ≈ 6pt)
    ///   固定 frame 让 hover bg 圆角矩形 视觉尺寸严格 28pt, 跟系统 toolbar 对齐
    ///   之前 29pt 偏大 1pt, 7 个 button 视觉"略胖"
    static let toolbarFrame: CGFloat = 28
}

// MARK: - V6.63 (P5.4): Sheet metrics — sheet / window 尺寸字面量收口
//
// 设计原则：
// - 集中所有跨文件复用 sheet / preview 尺寸 (频率 >= 3 的高频 token)
// - 单文件用一次的保留字面量 (低频 token 收口 ROI 低)
// - 用 static let width/height 而非 enum case (类型 CGFloat, 直接作 .frame 参数)
//
// 4 个高频 sheet 尺寸 (frequency >= 3)：
//   600×400 (preview) / 320×480 (preview) / 320×600 (TrashDetailView) / 220×600 (SidebarView preview)
//
enum SheetMetrics {
    /// V6.63 NEW: 标准 sheet 内容尺寸 — 600 × 400
    ///   - EmptyStateView 4 个 preview (4 处)
    ///   - MarqueeHintView popover (1 处)
    static let standardWidth: CGFloat = 600
    static let standardHeight: CGFloat = 400

    /// V6.63 NEW: 紧凑 sheet 内容尺寸 — 320 × 480
    ///   - EmptyStateView preview (1 处)
    ///   - TrashDetailView compact (1 处)
    static let compactWidth: CGFloat = 320
    static let compactHeight: CGFloat = 480

    /// V6.63 NEW: 垂直 sheet 内容尺寸 — 320 × 600
    ///   - TrashDetailView 默认 (1 处)
    ///   - MultiSelectDetailView (1 处)
    static let tallWidth: CGFloat = 320
    static let tallHeight: CGFloat = 600

    /// V6.63 NEW: 侧栏 preview 尺寸 — 220 × 600
    ///   - SidebarView preview (1 处)
    static let sidebarPreviewWidth: CGFloat = 220
    static let sidebarPreviewHeight: CGFloat = 600
}

// MARK: - V6.95.4 (visual V-2.6): PopoverMetrics — popover 内部 padding/spacing 收口
//
// 用途: 4 个 popover (FilterPanel / FilterUnified / OptionList / SortField) 内部布局统一
// 范围: 3 类 (padding / sectionGap / rowHeight)
//
// V-2 阶段: 仅加 token, 4 个 popover 改写在 P2-3 (V-3 阶段)

enum PopoverMetrics {
    /// 12pt — popover 内容区外 padding (跟 Spacing.md 一致)
    static let padding: CGFloat = 12
    /// 6pt — popover 内 section 间 gap (跟 Spacing.xsPlus 一致)
    static let sectionGap: CGFloat = 6
    /// 28pt — popover row 高度 (跟 macOS 真版 NSPopover row 一致)
    static let rowHeight: CGFloat = 28
}

// MARK: - 旧 Palette 兼容层（V3.1 保留，Phase 2+ 逐步替换）
//
// 旧代码引用的 token 仍然可用，内部重定向到 Surface。

enum Palette {
    // 背景层级
    static let cellBackground = Surface.elevated
    // V3.6.14: 暗色下用 NSColor.quaternaryLabelColor 系统色（自动适配）
    static let cellEmpty = Color(nsColor: .quaternaryLabelColor)
    static let cellFilled = Color(nsColor: .quaternaryLabelColor).opacity(0.7)

    // 分隔线 / 边框
    // V3.6.14: 暗色下用 NSColor.controlBackgroundColor 系统色
    static let chipBackground = Color(nsColor: .controlBackgroundColor)

    // 强调色
    static let selectionOverlayMulti = Surface.selectedStrong
    static let selectionBorder = Color.accentColor

    // 状态色
    static let destructive = Surface.destructive
}

// MARK: - App Accent（V3.5.x 引入：可主题化的应用强调色）
//
// 设计意图：让占位/装饰性视图（如 MultiSelectDetailView 的图标）引用一个
// 语义化的"app 强调色"。
// V3.5.18：用户可在 SettingsView 里切换强调色，setter 重新启用。

private struct AppAccentEnvironmentKey: EnvironmentKey {
    static let defaultValue: Color = .accentColor
}

extension EnvironmentValues {
    /// App 级别的强调色，供装饰性视图使用
    var appAccent: Color {
        get { self[AppAccentEnvironmentKey.self] }
        set { self[AppAccentEnvironmentKey.self] = newValue }
    }
}

// MARK: - 动效（V3.6.11 NEW：统一动画 token；V6.XX reduceMotion）
//
// 设计原则：
// - 增加 reduceMotionOverride 标志——系统开启"减少动态效果"时所有 token 返回 nil
// - V4.0.0: standard / medium 改从 easeInOut → spring
// - V4.0.0: springGentle 重命名为 interactive
//
// 用法：
// ```
// .animation(Animations.standard, value: isHovered)
// withAnimation(Animations.quick) { ... }
// ```

/// 全局减少动态效果标志——由 AppDelegate 在启动时从 NSWorkspace 读取并监听系统设置变化
var reduceMotionOverride: Bool = false

enum Animations {
    /// 按压反馈——macOS 原生按压几乎无动画，极短 50ms 避免闪烁
    static var press: Animation? { reduceMotionOverride ? nil : .easeInOut(duration: 0.05) }
    /// 快：150ms，多选 toggle、焦点切换、沉浸式淡入
    static var quick: Animation? { reduceMotionOverride ? nil : .easeInOut(duration: 0.15) }
    /// 标准 spring——hover、选中、Chrome 显示（macOS 系统默认弹簧曲线）
    static var standard: Animation? { reduceMotionOverride ? nil : .interactiveSpring }
    /// 中等 spring——视图模式切换、sidebar 显隐（同 standard，语义别名）
    static var medium: Animation? { reduceMotionOverride ? nil : .interactiveSpring }
    /// 弹性 spring：toast 弹出 / 选中 / sidebar 进出
    static var interactive: Animation? { reduceMotionOverride ? nil : .spring(response: 0.35, dampingFraction: 0.85) }
    /// V4.0.0 兼容别名——旧代码用 springGentle 的地方仍能编译
    static var springGentle: Animation? { interactive }
    /// 弹性更"Q"的 spring（带轻微反弹，用于 toast / 重要操作确认）
    static var bouncy: Animation? { reduceMotionOverride ? nil : .spring(response: 0.4, dampingFraction: 0.7) }

    /// V6.95.5 (visual V-3 P2-5): 极快淡入 (100ms) — 缩略图/图片加载完淡入
    ///   之前 PhotoThumbnailView:315 用 .easeOut(duration: 0.1) 字面量
    ///   100ms 是 macOS 真版图片淡入标准 (Photos.app / Finder)
    static var fadeIn: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.1) }
    /// V6.95.5: tooltip 显隐 (200ms ease-in-out) — macOS 系统 tooltip 节奏
    ///   Photos.app toolbar tooltip 出现延迟 500ms, 但显隐 200ms 平滑
    static var tooltip: Animation? { reduceMotionOverride ? nil : .easeInOut(duration: 0.2) }
    /// V6.95.5: popover 显隐 (180ms spring) — Photos 真版 popover 弹跳节奏
    ///   SwiftUI popover 系统自带动画, 但 toolbar dropdown (showingFilter 等) 可显式用
    static var popover: Animation? { reduceMotionOverride ? nil : .spring(response: 0.18, dampingFraction: 0.9) }
    /// V6.95.5: toast 淡入淡出 (300ms spring) — Photos 真版 toast 节奏
    ///   ToastView 已有 interactive 替代, 这个 token 留给未来统一
    static var toast: Animation? { reduceMotionOverride ? nil : .spring(response: 0.3, dampingFraction: 0.85) }

    /// V6.95.7 (visual V-5 T4): toolbar hover 加速 — 100ms interactiveSpring
    ///   之前 ToolbarButtonStyle 用 Animations.standard (.interactiveSpring 默认 0.18s)
    ///   鼠标进入 0.18s 后才切 medium weight, 偏慢半拍 — Photos.app 真版 hover ~0.10s 几乎"跟手"
    ///   interactiveSpring 0.10s / 默认 damping 1.0 (无 overshoot, 跟手无弹跳)
    static var toolbarHover: Animation? { reduceMotionOverride ? nil : .interactiveSpring(response: 0.10) }
    /// V6.95.7: toolbar 按压加速 — 60ms easeOut
    ///   之前用 Animations.press (50ms easeInOut), 工具栏按压偏 eureka 一点 — Photos 真版极快
    ///   easeOut (60ms) 比 easeInOut 更适合按压: 立刻响应, 末端减速避免刺眼
    static var toolbarPress: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.06) }
}

// MARK: - V4.0.0 NEW: 工具栏样式 token

enum ToolbarStyle {
    /// macOS 原生 toolbar 高度（unified 模式系统决定，留常量给测试）
    static let height: CGFloat = 52       // unified 默认
    static let heightCompact: CGFloat = 28 // V4.0.2 用户选"紧凑"
    static let spacing: CGFloat = 8        // ToolbarItem 之间

    // V4.3.0 删除：自绘按钮相关 token（已不再用）
    //   - highlightRadius (RoundedRect 圆角)
    //   - buttonRestingTint / HoverTint / ActiveTint (Color.primary.opacity 等级)
    //
    //   V4.2.x 5 轮在自绘 buttonStyle 上反复调，最终回归原生 Button + Label，
    //   所有按钮 hover / focus / pressed 由 macOS 系统接管，无需 token
    //
    //   V4.8.1: 删 ToolbarSearchField 自绘——用 NSSearchField (AppKit 原生) 替代
}

// MARK: - V4.0.0 NEW: 窗口 chrome token

enum WindowChrome {
    /// hiddenTitleBar 后，内容区起始 Y 偏移
    static let topInset: CGFloat = 0
    /// 侧栏"折叠/展开"按钮的额外 padding
    static let navButtonPadding: CGFloat = 12
}

// MARK: - V4.6.0 NEW: 侧栏视觉 token
//
// 设计原则：
// - 行高 28pt 是 macOS Photos / Finder 侧栏标准
// - 字号 13pt label + 11pt count 平衡"内容可读性"与"密度"
// - 智能 folder icon 用语义色——一眼区分内容类型（重复/最近/大图/收藏/最近删除）
// - 选中态高亮 0.12 opacity——比 hover (0.04) 强 3 倍，视觉锤足够
//
// 与 V4.4.5 cell 浅框教训呼应：sidebar 不放 resting shadow、不放 hover shadow，
// 仅靠 background 颜色变化区分状态——避免 5 个浅框真凶链

enum SidebarStyle {
    // ─── 行 (row) ───
    /// 行高——macOS Photos / Finder 侧栏标准
    static let rowHeight: CGFloat = 28
    /// 行内左右 padding（视觉上不到侧栏边缘，配合背景 padding 形成 inset 效果）
    static let rowHorizontalPadding: CGFloat = 8
    /// 行背景外侧 padding（让背景不到侧栏边缘 4pt，macOS 标准风格）
    static let rowBackgroundInset: CGFloat = 4
    /// 行圆角——用 Radius.sm (6pt) 与其他 UI 组件统一
    static let rowCornerRadius: CGFloat = Radius.sm
    /// 行内 icon↔text 间距
    static let rowIconTextSpacing: CGFloat = 8
    /// 行内 text↔count 最小间距
    static let rowTextCountSpacing: CGFloat = 4

    // ─── 图标 (icon) ───
    /// icon 字号——与 label 字号 13pt 一致
    static let iconSize: CGFloat = 13
    /// icon 字重
    static let iconWeight: Font.Weight = .medium
    /// icon 框架宽度（让所有 icon 对齐）
    static let iconFrameWidth: CGFloat = 18

    // ─── 文字 (label + count) ───
    /// V6.96: 改 .body semantic — 13pt + 自动响应 Dynamic Type (跟 macOS 真版 sidebar 一致)
    /// V4.6.0 之前 .callout (16pt) 太大, V6.95 改 13pt 硬编码不响应 Dynamic Type
    /// 现在 .body macOS 默认 13pt, 大字号设置下自动放大
    static let labelFont: Font = .body
    /// label 选中态字重——加粗视觉锤 (macOS 真版 sidebar 选中 = semibold + tint color)
    static let labelSelectedFont: Font = .body.weight(.semibold)
    /// V6.96: count 改 .caption semantic — 12pt + 自动响应 Dynamic Type
    /// V6.95 改 12pt 硬编码不响应 Dynamic Type, 现在 .caption 12pt 默认
    /// .monospacedDigit() 保留 — count 数字宽度不抖动 (e.g. "9" vs "1234" 等宽)
    static let countFont: Font = .caption.monospacedDigit()

    // ─── 状态色 ───
    /// hover 背景色——Surface.hover 0.04
    static let hoverBackground: Color = Surface.hover
    /// V6.96: 选中背景色改 Color.accentColor.opacity(0.15) — 跟 macOS Sonoma+ Photos 真版 sidebar 一致
    ///   之前 NSColor.selectedContentBackgroundColor 是系统灰色, 跟 accentColor 脱钩
    ///   Photos 真版选中态用 accent color tint (半透明), 视觉跟当前 accent 主题一致
    ///   .opacity(0.15) 跟 macOS Sonoma+ List 选中态 tint alpha 一致
    static let activeBackground: Color = Color.accentColor.opacity(0.15)
    /// 兼容老调用方 — 实际不再使用 (V6.96 改 activeBackground 替代)
    static let activeBackgroundLegacy: Color = Color(nsColor: .selectedContentBackgroundColor)
    static func activeBackground(for colorScheme: ColorScheme) -> Color {
        activeBackground
    }
    /// 默认 label 颜色
    /// macOS 原生 sidebar 标签用 .labelColor（等价于 .primary），不做 0.85 降权
    static let labelDefault: Color = .primary
    /// hover label 颜色
    static let labelHover: Color = Color.primary
    /// V6.96: 选中 label 颜色 — 改 .accentColor (跟 macOS Sonoma+ 真版一致)
    ///   之前 .white 适配旧 NSColor.selectedContentBackgroundColor (灰色)
    ///   现在 activeBackground 改 accentColor.opacity(0.15) (彩色 tint), label 跟 icon 用 .accentColor 视觉统一
    static let labelActive: Color = .accentColor
    /// 默认 icon 颜色
    static let iconDefault: Color = Color.secondary
    /// V6.96: hover/选中 icon 颜色 — 改 .accentColor (跟 labelActive 一致)
    static let iconActive: Color = .accentColor

    // ─── section header ───
    /// V6.23 (文本 token 统一): section header 字号 12pt → 11pt
    ///   之前 12pt 跟行 label 13pt 差仅 1pt, 视觉上 header 跟 row 几乎平级
    ///   现在 11pt = 跟 countFont 同 size + uppercase + semibold 三重视觉锤区分 header vs row
    ///   跟 macOS Photos.app 实测比例一致 (header 11pt / row label 13pt / count 11pt)
    static let headerFont: Font = .system(size: 11, weight: .semibold)
    /// V6.23: section header 颜色 secondary @ 0.85 → 0.65
    ///   之前 0.85 跟 labelDefault 0.85 平级, header 视觉权重跟 row label 一样 → header 不像"次要"
    ///   现在 0.65 = header 是"分组标签", 比 row label 浅一档, 视觉层级清晰
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.65)——系统色自动适配暗色
    static let headerColor: Color = Color(nsColor: .tertiaryLabelColor)
    /// section header 上下 padding——视觉分组空间
    static let headerPaddingHorizontal: CGFloat = 12
    static let headerPaddingTop: CGFloat = 10
    // V6.54 (design polish): headerPaddingBottom 4 → 8 — 之前 4pt 太挤, section 之间视觉呼吸不足
    //   Photos 真版 section header 上下各有 8-12pt 留白, 让 '我的图馆 / 智能文件夹 / 我的文件夹 / 标签'
    //   之间有清晰分组感
    static let headerPaddingBottom: CGFloat = 8
    /// section header icon↔title 间距
    static let headerIconSpacing: CGFloat = 5
    // V6.23: 删 headerFontSize + headerIconSize 死代码 (0 引用, 跟 SidebarSectionHeader 的 .font(headerFont) 重复定义)
    //   之前注释混乱: V4.48.0 改 11pt → 12pt, 跟 PopoverStyle 同名 token 撞名 — 全部清掉
    // V6.62 (P4.1): SidebarSectionHeader.swift 已删 — header* token 改用 DisclosureGroup 系统风格, 保留作未来扩展用

    // ─── 智能 folder icon 语义色 ───
    //
    // 一眼区分内容类型——不依赖文案理解
    // 色板：色相分散（HLS space 60°+ 间隔），避免混淆
    //
    /// 重复图——橙色（警示/注意）
    static let iconColorDuplicate: Color = .orange
    /// 最近 7 天——蓝色（新鲜/时间）
    static let iconColorRecent: Color = .blue
    /// 大图——紫色（文件体积/重量）
    static let iconColorLarge: Color = .purple
    // V5.8: 砍 iconColorFavorite——V5.7 砍 .favorites 侧边栏后无 caller
    //   收藏 = 评分 ≥ 5，由筛选 popover 体现
    /// 最近删除——橙色（警示，与重复图共用色族但更饱和）
    /// 条件：trashed > 0 时显示，空时不显示（保持简洁）
    static let iconColorTrash: Color = .orange
}

// MARK: - V4.0.0 NEW: 材质 token（集中管理 .regularMaterial / .quaternary 等）

enum Material {
    /// drop overlay 背景（半透明 + blur）
    ///   .regularMaterial: 全屏 overlay 需要视觉重量抢眼, 不调 .bar
    static let dropOverlay: AnyShapeStyle = AnyShapeStyle(.regularMaterial)
    /// status bar 背景（半透明 + blur，自动适配暗色）
    /// V6.12.4: .regularMaterial → .bar——跟 sidebar / titlebar 统一 chrome 强度
    ///   之前用 .regularMaterial 比 sidebar 的 .bar 重一档, 视觉 4 种强度混用不统一
    static let statusBar: AnyShapeStyle = AnyShapeStyle(.bar)
    /// toolbar segmented 容器（替代旧 Surface.toolbarControl 的实心色）
    static let toolbarControl: AnyShapeStyle = AnyShapeStyle(.quaternary)
    /// confirmation dialog 卡片
    ///   .regularMaterial: 对话框需要视觉重量让用户聚焦, 不调 .bar
    static let dialog: AnyShapeStyle = AnyShapeStyle(.regularMaterial)
}

// MARK: - V4.0.1 NEW: 状态栏升级指标

enum StatusBarMetrics {
    static let height: CGFloat = 24
    static let progressBarHeight: CGFloat = 3
    static let popoverWidth: CGFloat = 360
}

// MARK: - V4.0.1 NEW: 搜索框指标

enum SearchFieldMetrics {
    // V4.0.0.4: 240 → 200pt——视觉上不再抢戏（toolbar 整体更平衡）
    // V4.2.3: 200 → 170pt——给两侧按钮组让出呼吸空间
    // V4.2.4: 170 → 180pt——170 装不下原 placeholder "搜索文件名、标签、备注"
    //   配合 placeholder 缩短为 "搜索照片、标签..." 两手抓
    // V5.81: 180 → 150pt——placeholder 现在 "搜索照片、标签..." 短, 180pt 偏宽
    //   缩 30pt 给 toolbar 两侧按钮组 (4×28pt=112pt + 30pt 富余) 让出更多呼吸空间
    static let width: CGFloat = 150
    static let widthExpanded: CGFloat = 360  // 展开历史时（V4.0.1 智能搜索）
    static let height: CGFloat = 30          // V4.0.0.4 与其他 item 对齐
}

// MARK: - V4.0.2 NEW: 窗口模式指标

enum WindowModeMetrics {
    /// viewerOnly 模式下的工具栏高度（紧凑）
    static let viewerToolbarHeight: CGFloat = 32
    /// viewerOnly 模式下的图片 padding
    static let viewerImagePadding: CGFloat = 40

    // V6.12: 沉浸式 chrome padding (Q11) — ImmersivePhotoView 的 top/bottom chrome
    //   transl material pill 浮动在大图上方/下方, padding 既要"远离大图边缘"又要"不超屏幕"
    //   top/bottom chrome 用不同 padding——top 紧凑 (10V/24H), bottom 舒展 (12V/60H)
    //   因为 bottom chrome 含翻页箭头 + 索引 + 进度条, 需要更宽水平空间避免拥挤

    /// 顶部 chrome 内距——上下 (文件名 + 关闭按钮)
    /// 2026-06-29 P0 immersive polish: 10pt → 8pt
    ///   Photos 真版 immersive chrome vertical padding 6-8pt, chrome 高度更紧凑 (~32pt vs 40pt)
    ///   10pt 偏松, 浮岛感弱
    static let immersiveTopVerticalPadding: CGFloat = 8
    /// 顶部 chrome 内距——左右
    static let immersiveTopHorizontalPadding: CGFloat = Spacing.lg
    /// 底部 chrome 内距——上下 (翻页箭头 + 索引 + 进度条)
    /// 2026-06-29 P0 immersive polish: Spacing.md(12pt) → 10pt
    ///   Photos 真版 immersive chrome 8-10pt, 底部因有 chevron + 索引 + 进度条 3 行稍大于顶
    ///   Spacing.md 12pt 偏松, 浮岛高度偏大
    static let immersiveBottomVerticalPadding: CGFloat = 10
    /// 底部 chrome 内距——左右 (宽于顶部, 因为有 3 段内容)
    static let immersiveBottomHorizontalPadding: CGFloat = 32
    /// 顶部 chrome 外距——左右 (屏幕边缘到 pill 的距离)
    static let immersiveTopOuterHorizontal: CGFloat = Spacing.xxl
    // V6.95.34 (批 1 P0-2): immersiveTopOuterTop 60 → 32 (贴顶部安全区下沿)
    //   之前 60pt: chrome 悬浮在屏幕上半部, 跟 Photos 真版不一致
    //   V6.95.34 audit 改 32: Photos 真版 ~20-30pt
    // 2026-06-29 polish: 32 → 12 — Photos Sonoma+ 真版实测
    //   真版顶 chrome 距屏顶 8-12pt (几乎贴顶), 32pt 偏下"悬浮", 不像 macOS Photos 浮岛
    //   immersive 是全屏 overlay, toolbar/status bar 已被覆盖, 不需要避让
    //   12pt 是 Photos 真版 8-20pt 范围中位
    /// 顶部 chrome 外距——上 (Photos 真版 12pt, 接近贴顶, 浮岛风格)
    static let immersiveTopOuterTop: CGFloat = 12
    /// V6.95.8 (V-5 T6): 底部 chrome 外距——左右 60pt → 32pt (Spacing.xxl)
    ///   之前 top 用 immersiveTopOuterHorizontal = Spacing.xxl (24pt), bottom 用 60pt
    ///   两个 chrome 视觉宽度感不对齐 — top 窄, bottom 宽, 浮岛不对称
    ///   Photos 真版 immersive: 上下两个 chrome pill 视觉宽度感一致 (浮岛模式)
    ///   32pt 跟 top 对齐, 留出 24pt 屏边到 chrome 距离, Photos 真版实际节奏
    static let immersiveBottomOuterHorizontal: CGFloat = Spacing.xxl
    // 2026-06-29 polish: immersiveBottomOuterBottom 36 → 12 — 跟顶 chrome 对称 + Photos 真版范式
    //   之前 36pt: 注释说"避开 status bar 28pt + 8pt = 36pt", 但 immersive 是全屏 overlay,
    //   status bar 已被覆盖, 不需要避让 — 注释跟实际行为脱节
    //   现在 12pt: 跟顶 chrome 对称 (12/12), 浮岛居中
    //   Photos Sonoma+ 真版: 底 chrome 距屏底 8-20pt 范围, 12pt 中位
    /// 底部 chrome 外距——下 (Photos 真版 12pt, 跟顶 chrome 对称, 浮岛居中)
    static let immersiveBottomOuterBottom: CGFloat = 12

    // V6.95.1 part 6 follow-up-5: 详情浮层 (overlay) 视觉 token
    //   Photos 风格 inspector 浮层 — 浮在大图右侧, 不挤压大图
    //   3 档响应式宽度: 窗口 ≥ 1400 用 ideal 360pt, 1000~1400 用 compact 280pt, < 1000 隐藏

    /// 浮层理想宽度（窗口 ≥ 1400）
    static let immersiveOverlayIdealWidth: CGFloat = 360
    /// 浮层紧凑宽度（窗口 1000~1400）
    static let immersiveOverlayCompactWidth: CGFloat = 280
    /// 浮层响应式断点（≥ 此值用 idealWidth）
    static let immersiveOverlayWideBreakpoint: CGFloat = 1400
    /// 浮层响应式断点（< 此值隐藏浮层, 1000~wide 用 compact）
    static let immersiveOverlayCompactBreakpoint: CGFloat = 1000
    /// 浮层圆角
    static let immersiveOverlayCornerRadius: CGFloat = 12
    /// 浮层跟屏幕边缘的距离 (right / top / bottom)
    static let immersiveOverlayEdgePadding: CGFloat = 16
    /// 浮层阴影半径
    static let immersiveOverlayShadowRadius: CGFloat = 16
    /// 浮层阴影 Y 偏移
    static let immersiveOverlayShadowY: CGFloat = 4

    // V6.95.1 part 6 follow-up-6: chrome 自动隐藏时间（鼠标静止 N 秒）
    ///   0.5s 极快响应 — Photos 真版 hover 浮出速度
    ///   之前 follow-up-5 写 2.5s 太慢, 用户每次都等几秒才看到 chrome
    /// chrome 自动隐藏延迟（秒）
    static let chromeAutoHideDelay: TimeInterval = 0.5

    // V6.95.1 part 6 follow-up-5: 大图加载 retry 按钮尺寸
    /// retry 按钮高度
    static let retryButtonHeight: CGFloat = 32
}

// MARK: - V4.41.0 NEW: Popover 视觉 token
//
// 两个 popover（ViewOptions + Filter）共用同一套视觉 token。
// 之前 V4.36.x Filter 弃用 SwiftUI 改纯 AppKit（因为 SwiftUI intrinsic size 与 NSPopover
// 协商不一致导致 popover 裁切）——但视觉 token 没跟上 DesignTokens 系统。
// V4.41.0 抽 token 让两边引用，消除 11 项不一致点。
//
// 设计原则：
// - 段头：caption2 + uppercase + secondary（macOS Photos 标准）
// - item：28pt 居中高度（Photos 风格 44pt 太舒展，toolbar 风格 22pt 太紧凑）
// - 状态：active = accent + 白字；inactive = 6% primary 底 + primary 字
// - 暗色：全用系统色 token，自动适配
//
// SwiftUI / AppKit 双实现：ViewOptions 用 SwiftUI（popoverSegmentItem 风格），
// Filter 用 AppKit（NSButton + bezel）——token 字段两套并存，避免来回转换。

enum PopoverStyle {
    // V6.23: 删 8 个死代码 token (width/padding/sectionSpacing/columnGap/headerFontSize/headerWeight/
    //   headerWeightAppKit/headerIconSpacing/headerIconSize) — 全部 0 引用, 注释自己说"未用"
    //   之前 grep: PopoverStyle. 实际只用 segmentGap/activeTextAppKit/inactiveTextAppKit/itemFontSize/
    //   iconFontSize/stateTransitionDuration/activeBackgroundAppKit/itemCornerRadius/hostCornerRadius/
    //   hostBorderWidth — 这 10 个保留
    //   死代码来源: V4.42.0 ~ V4.72.0 多次实验, 段头 layout 改了几次, 旧 token 留 "兼容" 注释
    //   现在统一清掉 — token 数量从 18 → 10 (减少 44%), 后续阅读/维护更轻
    static let sectionSpacing: CGFloat = 10

    // ─── item 文字（list row） ───
    /// V4.72.0 NEW: item 文字字号——12pt
    ///   之前 L585 用 headerFontSize (11pt) 是错的——item 不是段头
    ///   12pt = macOS 系统 popover item 文字标准（Photos 实际 ~13pt）
    ///   item 24pt 配 12pt 字号 + 15pt icon = Photos 实际比例
    static let itemFontSize: CGFloat = 12
    /// 段头文字 uppercase（macOS Photos 风格）
    static let headerUppercased: Bool = true
    /// V4.43.1 NEW: 段头底边分隔线颜色——SwiftUI
    ///   段间视觉分组更明确（macOS Photos 风格）
    /// V4.53.0: 6% → 10% opacity——transl material 上保持可见
    ///   V4.47.0 transl 亮色后 6% 几乎不可见——段间"看起来糊"
    static let headerSeparatorColor: Color = Color.primary.opacity(0.10)
    /// V4.43.1 NEW: 段头底边分隔线颜色——AppKit 版
    /// V4.53.0: 0.06 → 0.10 opacity
    static let headerSeparatorColorAppKit: NSColor = NSColor(white: 0, alpha: 0.10)
    /// V4.43.1 NEW: 段头底边分隔线高度
    /// V4.53.0: 0.5 → 1pt——V4.47.0 transl 亮色后 0.5pt 太细
    static let headerSeparatorHeight: CGFloat = 1

    // ─── item（segment / list row） ───
    /// item 高度
    ///   V4.42.0: 28 → 32 (略增, 让 16pt icon + caption2 label 不挤)
    ///   V4.47.0: 32 → 28 (回收)——V4.45.0 transl material + 4 段全展开
    ///     让 popover 720pt 超窗口可视区。28pt 减 ~88pt 高度
    ///     仍能装下 16pt icon (item 减 4pt 不挡 icon) = Photos 平衡点
    ///   V4.64.0: 28 → 26 (向 macOS Photos 实际紧凑感靠拢)
    ///   V4.71.0: 26 → 24 (更接近 Photos 实际 22-24pt 范围)
    ///     装 15pt icon (item 减 9pt) + 1 列 row 间距 2pt = 更紧凑
    static let itemHeight: CGFloat = 24
    /// item 圆角——V4.42.0: 6 → 8 (略增, 更现代圆润)
    ///   V4.64.0: 8 → 4 (向 macOS Photos 实际风格靠拢)
    ///     Photos 排序 popover item 圆角很小（接近 0）
    ///     4pt = 微弱圆角，保留现代感 + Photos 紧凑感
    static let itemCornerRadius: CGFloat = 4
    /// segment 之间的间距——V4.42.0: 4 → 6 (相邻 segment 不再贴紧)
    static let segmentGap: CGFloat = 6
    /// 2 列布局的 VStack 行间距——V4.42.0: 2 → 4 (checkbox 行间更舒展)
    static let columnRowGap: CGFloat = 4
    /// item 内垂直 padding——V4.42.0 新增: 4pt (让 icon 不贴边)
    /// V4.52.0: 4 → 6pt (item 内 padding 增加——视觉"不挤")
    static let itemVerticalPadding: CGFloat = 6
    /// item 内水平 padding——V4.52.0 新增: 8pt (与垂直对称)
    ///   之前只有 .padding(.horizontal, 8) 散在代码——token 化 + 略增
    static let itemHorizontalPadding: CGFloat = 8
    /// icon 字号——V4.42.0 新增: 16pt (从 14pt 增, 与 itemHeight 32 比例协调)
    /// V4.47.0: 仍 16pt (item 28pt 装 16pt icon 上下 6pt 留白——更紧凑但图标清楚)
    /// V4.64.0: 16 → 15pt (向 macOS Photos 实际紧凑感靠拢)
    ///   26pt item 装 15pt icon 上下 5pt 留白 = 紧凑 Photos 风
    static let iconFontSize: CGFloat = 15

    // ─── 状态色（SwiftUI 版本） ───
    /// active 背景
    static let activeBackground: Color = .accentColor
    /// active 文字
    static let activeText: Color = .white
    /// inactive 背景
    ///   V4.42.0: primary.opacity(0.06) → 0.10 (更多可见度)
    ///   V4.46.0: 0.10 → 0.14 — transl material 上 10% 实际视觉仅 ~5%
    ///   14% 抵消 transl 透明度损失，保持 active vs inactive 区分度
    static let inactiveBackground: Color = Color.primary.opacity(0.14)
    /// inactive 文字
    static let inactiveText: Color = .primary
    /// V4.43.0 NEW: hover 背景——inactive items 在鼠标悬停时显示
    ///   14% → 18% (略加深，给"可点击"反馈)
    ///   active items 不变 (accent 实色，hover 加深没意义)
    static let hoverBackground: Color = Color.primary.opacity(0.18)

    /// V4.43.0 NEW: sort item 文字字号——12pt (原 13pt .callout)
    ///   缩小让 sort item 视觉密度与 segment item (icon 16pt + label 11pt) 更协调
    ///   V4.64.0: 12 → 13pt (向 macOS Photos 实际紧凑感靠拢)
    ///     13pt 是 macOS 系统 popover 文字标准——itemHeight 26pt 配 13pt
    static let sortItemFontSize: CGFloat = 13

    // ─── 状态色（AppKit 版本） ───
    /// active 背景：NSColor.controlAccentColor（与 SwiftUI .accentColor 同源）
    static let activeBackgroundAppKit: NSColor = .controlAccentColor
    /// active 文字
    static let activeTextAppKit: NSColor = .white
    /// inactive 背景
    ///   V4.42.0: 6% black → 10% black (更多可见度)
    ///   V4.46.0: 0.10 → 0.14 — transl material 上 10% 实际视觉仅 ~5%
    ///   14% 抵消 transl 透明度损失，保持 active vs inactive 区分度
    static let inactiveBackgroundAppKit: NSColor = NSColor(white: 0, alpha: 0.14)
    /// inactive 文字
    static let inactiveTextAppKit: NSColor = .labelColor
    /// V4.43.1 NEW: 状态变化过渡动画时长
    ///   0.15s easeInOut——macOS 标准 "瞬时但不突兀" 过渡
    ///   V4.17.0 DetailView spring 动画 (response 0.4, damping 0.8) 偏 Q 弹
    ///   popover state 切换用更短更平——避免 "Q 弹" 在快速点击时累赘
    static let stateTransitionDuration: Double = 0.15

    // ─── V4.79.0 NEW: 顶层 popover host 视觉 token ───
    /// popover host 圆角——12pt
    ///   item cornerRadius (4pt) 之外另设——host 比 item 大
    ///   V4.45.0 FilterPopoverViewController 写死 12——抽 token
    ///   V4.77.0 ViewOptionsPopoverHostController 写死 12——同上
    static let hostCornerRadius: CGFloat = 10
    /// popover host 边框宽度——0.5pt
    ///   V4.67.0 引入——dark mode + transl material 边界强化
    /// macOS Sonoma+ NSPopover 默认无边框——0.5pt 边框是旧版遗留，移除让系统接管
    static let hostBorderWidth: CGFloat = 0

    // ─── V4.79.0 NEW: 顶层 popover 4 类别行专用 token ───
    /// V5.63-3: 类别行高度 32→40pt——更易点击 target + 视觉 breathing, 仿 macOS Photos
    static let categoryRowHeight: CGFloat = 40
    /// 类别行 icon 字号——15pt（与 item icon 一致）
    static let categoryRowIconSize: CGFloat = 15
    /// 类别行 chevron 字号——9pt（chevron 比 icon 小——次要视觉元素）
    static let categoryRowChevronSize: CGFloat = 9
    /// V5.63-3: count badge 数字字号 11→10pt——更轻量, 仿 macOS Photos
    static let categoryRowCountBadgeSize: CGFloat = 10
    /// 类别行 count badge 高度——16pt（圆形/胶囊形高度）
    static let categoryRowCountBadgeHeight: CGFloat = 16
    /// V5.63-3: count badge 背景透明度 12→10% accent——更轻, 不与整行 tint 争抢对比
    static let categoryRowCountBadgeOpacity: CGFloat = 0.10
}
