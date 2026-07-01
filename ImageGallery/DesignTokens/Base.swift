//
//  Base.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 5 个基础 token:
//  - Spacing (4pt 倍数间距系统)
//  - Radius (圆角系统)
//  - Surface (语义化表面色, 自适应暗色)
//  - Elevation (微妙阴影系统, 含 ElevationStyle struct)
//  - Material (材质 token: .regularMaterial / .quaternary 等)
//
//  跨 enum 引用最密的一类 (Surface 被引用 8+ 次, Spacing 8+ 次), 集中维护
//  避免 caller 重复 import 多个文件。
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
    // V6.95.3 (visual V-1.0): 6pt 半档 — 介于 xs (4) 和 sm (8) 之间
    //   Photos.app chip 间距 / FlowLayout item 间距 / Settings 短 label 间距都用 6pt
    //   之前 5 处用字面量 spacing: 6 (ActiveFiltersBar HStack / DetailView FlowLayout 等)
    static let xsPlus: CGFloat = 6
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
    // ─── 文本层级 ───
    static let textPrimary = Color.primary
    static let textSecondary = Color.secondary
    /// 用 NSColor.tertiaryLabelColor 替代 secondary.opacity(0.7)——系统色自动适配暗色
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    // ─── 状态色 ───
    static let favorite = Color.yellow
    static let destructive = Color.red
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
// MARK: - V4.0.0 NEW: 材质 token（集中管理 .regularMaterial / .quaternary 等）

enum Material {
    /// drop overlay 背景（半透明 + blur）
    ///   .regularMaterial: 全屏 overlay 需要视觉重量抢眼, 不调 .bar
    static let dropOverlay: AnyShapeStyle = AnyShapeStyle(.regularMaterial)
}
