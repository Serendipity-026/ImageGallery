//
//  Layout.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出, 集中管理 4 个尺寸 token:
//  - LayoutMetrics (视图局部尺寸字面量: 缩略图 corner / cell padding)
//  - SheetMetrics (sheet / window 尺寸: standard / compact / tall / sidebar preview)
//  - PopoverMetrics (popover 内部 padding/spacing)
//  - WindowModeMetrics (窗口模式: immersive / normal / viewer toolbar)
//
//  4 个 enum 互引用 (WindowModeMetrics 用 Spacing.lg/md 等), 集中维护。
//

import SwiftUI
import AppKit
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
    /// 24pt — toolbar 主 icon / Settings row 标题 icon (大)
    static let iconMd: CGFloat = 24
    /// 28pt — immersive chrome button / 浮层大 icon (特大)
    static let iconLg: CGFloat = 28

    // MARK: - Button 尺寸 (3 档)
    /// 32pt — standard button (Photos 真版 button 默认)
    static let buttonMd: CGFloat = 32
    /// 44pt — 大 button (Photos 真版 toolbar slider track / immersive chrome 翻页按钮)
    static let buttonLg: CGFloat = 44

    // MARK: - 缩略图拖拽预览 (V3.7.2 起)
    /// 96pt — drag preview 缩略图尺寸 (PhotoThumbnailView dragPreview)
    static let thumbDrag: CGFloat = 96

    // MARK: - 视图列宽 (跟 SheetMetrics 互补)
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
//   600×400 (preview) / 320×480 (preview) / 320×600 (空缺) / 220×600 (SidebarView preview)
//   (V6.98 删 TrashDetailView + MultiSelectDetailView, 320×600 暂空, 留给未来 batch sheet)
//
enum SheetMetrics {
    /// V6.63 NEW: 标准 sheet 内容尺寸 — 600 × 400
    ///   - EmptyStateView 4 个 preview (4 处)
    ///   - MarqueeHintView popover (1 处)
    static let standardWidth: CGFloat = 600
    static let standardHeight: CGFloat = 400

    /// V6.63 NEW: 紧凑 sheet 内容尺寸 — 320 × 480
    ///   - EmptyStateView preview (1 处)
    ///   - (V6.98 删 TrashDetailView, 1 处空缺, frequency 仍 >= 3 因为 EmptyStateView 4 preview 占 4 处)
    static let compactWidth: CGFloat = 320
    static let compactHeight: CGFloat = 480

    /// V6.63 NEW: 垂直 sheet 内容尺寸 — 320 × 600
    ///   - (V6.98 删 TrashDetailView + MultiSelectDetailView, 2 处空缺, frequency < 3)
    ///   - V6.98 评估: 降级为低频, 收口 ROI 低, 保留数值供未来 batch sheet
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
    /// 28pt — popover row 高度 (跟 macOS 真版 NSPopover row 一致)
    static let rowHeight: CGFloat = 28
}

// MARK: - V4.0.2 NEW: 窗口模式指标

enum WindowModeMetrics {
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
    /// 浮层跟屏幕边缘的距离 (right / top / bottom)
    static let immersiveOverlayEdgePadding: CGFloat = 16

    // V6.95.1 part 6 follow-up-6: chrome 自动隐藏时间（鼠标静止 N 秒）
    ///   0.5s 极快响应 — Photos 真版 hover 浮出速度
    ///   之前 follow-up-5 写 2.5s 太慢, 用户每次都等几秒才看到 chrome
    /// chrome 自动隐藏延迟（秒）
    static let chromeAutoHideDelay: TimeInterval = 0.5

    // V6.95.1 part 6 follow-up-5: 大图加载 retry 按钮尺寸
    /// retry 按钮高度
    static let retryButtonHeight: CGFloat = 32
    /// V6.97.0 test-fix: 补 static let (PopoverStyleTokensTests L128 引用)
    ///   32pt 跟 macOS Photos 真版 viewer toolbar 高度一致
    static let viewerToolbarHeight: CGFloat = 32
}

