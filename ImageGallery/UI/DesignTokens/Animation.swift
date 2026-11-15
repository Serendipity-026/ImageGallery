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
// .animation(Animations.hoverFeedback, value: isHovered)
// withAnimation(Animations.zoomSnap) { ... }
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
    /// Resolves an animation against both SwiftUI's environment value and the
    /// shared AppKit accessibility preference mirrored by AppDelegate.
    static func resolved(_ animation: Animation?, reduceMotion environmentValue: Bool) -> Animation? {
        guard !AccessibilityDisplayPreferencePolicy.shouldReduceMotion(
            environmentValue: environmentValue,
            sharedValue: reduceMotionOverride
        ) else {
            return nil
        }
        return animation
    }

    // MARK: Direct manipulation

    /// Native button presses are nearly immediate and never scale the control.
    static var press: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.05) }
    /// Pointer hover should settle quickly without spring overshoot.
    static var hoverFeedback: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.09) }
    /// Selection and focus rings change without moving photo content.
    static var selectionFeedback: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.12) }

    /// AppKit-backed grid cells use the same durations while changing CALayer
    /// properties, keeping native and SwiftUI thumbnail feedback in step.
    static var hoverFeedbackDuration: TimeInterval { reduceMotionOverride ? 0 : 0.09 }
    static var selectionFeedbackDuration: TimeInterval { reduceMotionOverride ? 0 : 0.12 }

    // MARK: Content and chrome

    /// Loaded image and viewer-content reveal.
    static var imageReveal: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.10) }
    /// Directional photo navigation: enough time for a new frame to travel
    /// in from its edge, without feeling like a page transition.
    static var photoNavigation: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.20) }
    /// The contextual filmstrip settles a little more gently than photo
    /// navigation because it also makes room for the bottom counter.
    static var filmstripVisibility: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.18) }
    /// Density changes reflow thumbnails and therefore use the same restrained
    /// pacing as filmstrip visibility.
    static var filmstripLayout: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.18) }
    /// Preview target and edge hints are chrome feedback, not content motion.
    static var filmstripPreview: Animation? { selectionFeedback }
    static var filmstripEdgeHint: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.12) }
    /// Bottom counters and other transient viewer chrome.
    static var chromeVisibility: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.14) }
    /// Toasts and persistent status banners use a small translation with no bounce.
    static var transientPresentation: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.17) }
    /// Empty-state content enters gently without an iOS-style pop.
    static var emptyStateReveal: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.16) }

    // MARK: Spatial continuity

    /// Zoom snaps are critically damped: spatial continuity without overshoot.
    static var zoomSnap: Animation? {
        reduceMotionOverride ? nil : .spring(response: 0.20, dampingFraction: 1.0, blendDuration: 0)
    }

    // MARK: Compatibility aliases

    /// Compatibility aliases keep older call sites restrained while features
    /// migrate to the semantic tokens above.
    static var quick: Animation? { selectionFeedback }
    static var standard: Animation? { chromeVisibility }
    static var medium: Animation? { emptyStateReveal }
    static var interactive: Animation? { transientPresentation }
    static var springGentle: Animation? { transientPresentation }
    static var fadeIn: Animation? { imageReveal }
    static var toolbarHover: Animation? { hoverFeedback }
    static var toolbarPress: Animation? { press }
}

enum MotionTransitions {
    /// A short top-edge movement keeps transient status chrome spatially clear
    /// without shifting the window's main layout.
    static let topStatus = AnyTransition.asymmetric(
        insertion: .opacity.combined(with: .offset(y: -8)),
        removal: .opacity
    )

    /// Bottom-anchored progress and completion results should rise from their
    /// own edge rather than borrowing the top status movement.
    static let bottomStatus = AnyTransition.asymmetric(
        insertion: .opacity.combined(with: .offset(y: 8)),
        removal: .opacity
    )
}
