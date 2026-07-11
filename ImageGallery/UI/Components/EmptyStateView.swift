//
//  EmptyStateView.swift
//  ImageGallery
//
//  EmptyStateView 统一空状态组件 — V6.149 拆 3 file
//    V3.6.9 NEW: 统一空状态组件
//    V4.9.0: 加 secondaryAction 支持双 CTA
//    V6.61: 视觉重做——圆形软色背景 + Photos.app 风格 icon 居中
//      - 新增 Style 枚举 (accent / neutral / warning / destructive)
//      - 取代 iconColor 参数 (style 自动派生 icon + backdrop 颜色)
//      - CTA 横向排列 (主右 / 次左), 符合 macOS 按钮惯例
//      - 标题改 .title2.semibold, 副标题限最大宽度 360pt 防止大窗口下拉伸
//    V6.96.19 (P2-3 polish): 首启动 "无图片" 场景 backdrop 用 app icon — 强化产品识别度
//    V6.149 拆 3 file:
//      - EmptyStateView.swift (本 file, ~78 行): 头 + 关联字段 + import + struct + Style + Action + stored property + var body wrapper + 2 计算属性 (backdropFill/iconTint)
//      - EmptyStateView+Body.swift (V6.149.1, 174 行): sub-view 主体 — nativeBody (ContentUnavailableView) + customBody (VStack+backdropIcon+title+subtitle+actionButtons) + 3 sub-view helper (backdropIcon/actionLabel/actionButtons)
//      - EmptyStateView+Preview.swift (V6.149.2, 89 行): 5 个 #Preview 段 (简单空状态 / 带主 CTA / 带主+次 CTA / 中性空回收站 / 错误存储不可用)
//
//  范式: struct View 抽 sub-view 跨 file 抽 extension (跟 V6.127 PhotoCellContent+Body 范式一致)
//    0 业务逻辑改动, 0 调用方变化 (EmptyStateView(...) 直接 init OK)
//
//  用法：
//  ```
//  EmptyStateView(
//      icon: IconNames.photoOnRectangleAngled,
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
//  关联字段:
//    - EmptyStateView.Action (主 file struct) — CTA 动作 (label / systemImage / onTap)
//    - EmptyStateView.Style (主 file enum) — 视觉样式 4 case
//    - ContentUnavailableView (SwiftUI macOS 15+) — nativeBody 配对
//    - Surface / Typography / Spacing / SheetMetrics / IconNames (Design tokens) — 配色/字号/spacing/icon 名
//    - NSApp.applicationIconImage (AppKit) — showAppIcon=true 时用真实 app icon
//

import SwiftUI

struct EmptyStateView: View {
    // V6.169.20: private -> internal — +Body 跨 file 调
    @State var appeared = false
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

    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback, Swift 6 mode 不允许 closure 默认 Sendable, 用 @unchecked escape hatch (V6.181 范式)
    /// 可选的 CTA 动作（按钮）
    struct Action: @unchecked Sendable {  // V6.323: 持 () -> Void callback, @unchecked escape hatch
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

    // V6.446 (P2 polish, 2026-07-05): CTA 按钮快捷键 — AppKit ⌘O 等系统快捷键接到 primaryAction
    //   之前 V6.21.4: CTA label 拼接 "(⌘O)" 字符串提示用户, 但按 button 不会触发
    //     用户必须走 File > Import... (菜单) 才能真正按 ⌘O 触发 — CTA 没自带快捷键
    //   改: 加 primaryActionShortcut 公开参数, EmptyStateView 暴露 keyboardShortcut 给 SwiftUI
    //   行为: 按 ⌘O 全局有效 (包括 EmptyStateView 不在屏时), 跟 menu ⌘O 共享绑定
    //   0 冲突: SwiftUI 同一 keyboardShortcut 多次绑定会覆盖警告, 我们这次只 1 处 primaryAction 绑定
    //   跟 V6.95.28 删 ⌘F hidden button 决策一致 — 用 SwiftUI 原生 binding, 不抢系统快捷键
    var primaryActionShortcut: KeyboardShortcut? = nil

    // MARK: - macOS 原生风格 (ContentUnavailableView)

     var backdropFill: Color {
        switch style {
        case .accent:       return Color.accentColor.opacity(0.12)
        case .neutral:      return Color.primary.opacity(0.06)
        case .warning:      return Color.orange.opacity(0.12)
        case .destructive:  return Color.red.opacity(0.12)
        // V6.202: @unknown default 兜底 — 未来 EmptyStateStyle 加新 case 走 .neutral
        @unknown default:    return Color.primary.opacity(0.06)
        }
    }

     var iconTint: Color {
        switch style {
        case .accent:       return .accentColor
        case .neutral:      return Surface.textSecondary
        case .warning:      return Color.orange
        case .destructive:  return .red
        // V6.202: @unknown default 兜底 — 未来 EmptyStateStyle 加新 case 走 .secondary
        @unknown default:    return .secondary
        }
    }
}

