//
//  Animation.swift
//  DesignTokens
//
//  统一动画 token, 减少散落 .animation / withAnimation 硬编码 duration.
//  支持 reduce motion.
//

import SwiftUI
// MARK: - 动效
//
// 设计原则：
// - 增加 reduceMotionOverride 标志——系统开启"减少动态效果"时所有 token 返回 nil
//
// 用法：
// ```
// .animation(Animations.standard, value: isHovered)
// withAnimation(Animations.quick) { ... }
// ```

/// 全局减少动态效果标志——由 AppDelegate 在启动时从 NSWorkspace 读取并监听系统设置变化
var reduceMotionOverride: Bool = false
/// Mirrors the system Increase Contrast preference for custom AppKit drawing.
var increaseContrastOverride: Bool = false

nonisolated enum AccessibilityDisplayPreferencePolicy {
    static func resolved(systemValue: Bool, uiTestOverride: Bool?) -> Bool {
        uiTestOverride ?? systemValue
    }

    static func shouldReduceMotion(environmentValue: Bool, sharedValue: Bool) -> Bool {
        environmentValue || sharedValue
    }
}

extension Notification.Name {
    static let imageGalleryAccessibilityDisplayPreferencesDidChange = Notification.Name(
        "ImageGallery.AccessibilityDisplayPreferencesDidChange"
    )
}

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
    /// 兼容别名, 旧代码用 springGentle 的地方仍能编译.
    static var springGentle: Animation? { interactive }
    /// 极快淡入 (100ms), 用于缩略图/图片加载完淡入.
    static var fadeIn: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.1) }

    /// Toolbar hover uses a faster spring to feel responsive under pointer movement.
    static var toolbarHover: Animation? { reduceMotionOverride ? nil : .interactiveSpring(response: 0.10) }
    /// Toolbar press is intentionally very short: immediate response with a soft finish.
    static var toolbarPress: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.06) }
}
