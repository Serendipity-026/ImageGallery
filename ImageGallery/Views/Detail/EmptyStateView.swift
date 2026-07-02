//
//  EmptyStateView.swift
//  ImageGallery
//
//  V3.6.9 NEW: 统一空状态组件。
//  V4.9.0: 加 secondaryAction 支持双 CTA
//  V6.61: 视觉重做——圆形软色背景 + Photos.app 风格 icon 居中
//    - 新增 Style 枚举 (accent / neutral / warning / destructive)
//    - 取代 iconColor 参数 (style 自动派生 icon + backdrop 颜色)
//    - CTA 横向排列 (主右 / 次左), 符合 macOS 按钮惯例
//    - 标题改 .title2.semibold, 副标题限最大宽度 360pt 防止大窗口下拉伸
//
//  用法：
//  ```
//  EmptyStateView(
//      icon: "photo.on.rectangle.angled",
//      title: "还没有图片",
//      subtitle: "拖入图片，或点击下方按钮开始添加",
//      style: .accent,
//      primaryAction: EmptyStateView.Action(
//          label: "导入图片",
//          systemImage: IconNames.squareAndArrowDown,
//          onTap: onImport
//      ),
//      secondaryAction: EmptyStateView.Action(
//          label: "了解更多",
//          onTap: showHelp
//      )
//  )
//  ```
//

import SwiftUI

struct EmptyStateView: View {
    @State private var appeared = false
    /// V6.61 NEW: 视觉样式——派生 backdrop 圆形填充色 + icon tint
    ///   取代之前的 iconColor 单独参数,让"视觉意图"统一管控
    enum Style {
        /// 引导类: 导入、查看 (蓝色圆形 + 蓝色 icon)
        case accent
        /// 预期空: 空文件夹/标签/回收站 (浅灰圆形 + 灰 icon)
        case neutral
        /// 警告: 临时性提示 (橙色圆形 + 橙色 icon)
        case warning
        /// 错误: 存储不可用等 (红色圆形 + 红色 icon)
        case destructive
    }

    /// 可选的 CTA 动作（按钮）
    struct Action {
        let label: String
        var systemImage: String? = nil
        let onTap: () -> Void
    }

    let icon: String
    let title: String
    var subtitle: String? = nil
    /// V6.61: 用 style 取代 iconColor,集中管控"意图 → 颜色"映射
    var style: Style = .accent
    /// 主操作（borderedProminent + 大尺寸）
    var primaryAction: Action? = nil
    /// 次要操作（bordered + 中尺寸）
    var secondaryAction: Action? = nil
    /// 是否使用原生 ContentUnavailableView 风格（macOS 15+）
    var useNativeStyle: Bool = false
    /// V6.96.19 (P2-3 polish): 首启动 "无图片" 场景 backdrop 用 app icon — 强化产品识别度
    ///   之前: nativeBody 走 Label(title, systemImage: icon) — 通用 SF Symbol (photo.on.rectangle.angled 等)
    ///     首启动用户打开 app, 看到通用 icon 不知道是哪个 app — 缺失产品识别锤
    ///   改: showAppIcon=true 时, Label 内部 icon 改用 NSApp.applicationIconImage — 真实 app icon
    ///     首启动场景下 ContentUnavailableView 顶部展示 app icon 圆形 → 立刻知道是哪个 app
    ///   仅 useNativeStyle=true 时生效 (useNativeStyle=false 走 customBody 圆形 backdrop + SF Symbol)
    ///   跟 Photos 真版 Preferences "首启动" 范式一致 (System Settings 启动页也展示 app icon)
    ///   NSApp.applicationIconImage nil 时 fallback SF Symbol (不会 crash)
    var showAppIcon: Bool = false

    @ViewBuilder
    var body: some View {
        if useNativeStyle {
            nativeBody
        } else {
            customBody
        }
    }

    // MARK: - macOS 原生风格 (ContentUnavailableView)

    private var backdropFill: Color {
        switch style {
        case .accent:       return Color.accentColor.opacity(0.12)
        case .neutral:      return Color.primary.opacity(0.06)
        case .warning:      return Color.orange.opacity(0.12)
        case .destructive:  return Color.red.opacity(0.12)
        }
    }

    private var iconTint: Color {
        switch style {
        case .accent:       return .accentColor
        case .neutral:      return Surface.textSecondary
        case .warning:      return Color.orange
        case .destructive:  return .red
        }
    }
}

#Preview("简单空状态") {
    EmptyStateView(
        icon: "photo",
        title: "选择一张图片",
        subtitle: "← → 切换 · ⌘+点击 多选 · ⌥+拖动 框选"
    )
    .frame(width: SheetMetrics.compactWidth, height: SheetMetrics.compactHeight)
}

#Preview("带主 CTA") {
    EmptyStateView(
        icon: "photo.on.rectangle.angled",
        title: "还没有图片",
        subtitle: "拖入图片，或点击下方按钮开始添加",
        primaryAction: EmptyStateView.Action(
            label: "导入图片",
            systemImage: IconNames.squareAndArrowDown
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("带主+次 CTA") {
    EmptyStateView(
        icon: "magnifyingglass",
        title: "没有匹配的照片",
        subtitle: "试试其他关键词，或清除搜索",
        primaryAction: EmptyStateView.Action(
            label: "清除搜索",
            systemImage: IconNames.xmarkCircle
        ) {},
        secondaryAction: EmptyStateView.Action(
            label: Copy.viewAll
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("中性 (空回收站)") {
    EmptyStateView(
        icon: "trash",
        title: "回收站是空的",
        subtitle: "删除的图片会在 30 天后自动清除",
        style: .neutral,
        primaryAction: EmptyStateView.Action(
            label: "查看全部",
            systemImage: "photo.on.rectangle.angled"
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}

#Preview("错误 (存储不可用)") {
    EmptyStateView(
        icon: "exclamationmark.triangle",
        title: "无法访问存储",
        subtitle: "请检查磁盘权限或重新连接",
        style: .destructive,
        primaryAction: EmptyStateView.Action(
            label: "重试",
            systemImage: "arrow.clockwise"
        ) {}
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
}
