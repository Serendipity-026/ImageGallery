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

/// Global reduce-motion override, refreshed on the main thread by AppDelegate
/// from NSWorkspace and system setting change notifications.
nonisolated(unsafe) var reduceMotionOverride: Bool = false
/// Mirrors the system Increase Contrast preference for custom AppKit drawing.
/// Mutated only on the main thread alongside `reduceMotionOverride`.
nonisolated(unsafe) var increaseContrastOverride: Bool = false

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

/// Times shared by SwiftUI, AppKit layers and the viewer's manual interpolation.
nonisolated enum MotionTiming {
    static let press = 0.075
    static let hover = 0.10
    static let selection = 0.13
    static let overlay = 0.16
    static let feedback = 0.17
    static let panel = 0.20
    static let navigation = 0.20
    static let viewer = 0.28
    static let filmstrip = 0.18
    static let reveal = 0.10
    // Delay only the placeholder. Decode and cached preview lookup start immediately.
    static let previewIndicatorDelay: Duration = .milliseconds(130)
    static let zoom = 0.20
    static let imageHandoff = 0.22
    static let documentHandoff = 0.10
    static let returnFade = 0.15
    static let dissolve = 0.18

    static func easedProgress(elapsed: TimeInterval, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 1 }
        let t = min(1, max(0, elapsed / duration))
        return t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t)
    }
}

private struct ControlMotion: ViewModifier {
    let hovered: Bool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        content
            .animation(
                enabled ? Animations.resolved(Animations.pressFeedback, reduceMotion: reduceMotion) : nil,
                value: pressed
            )
            .animation(
                enabled ? Animations.resolved(Animations.hoverFeedback, reduceMotion: reduceMotion) : nil,
                value: hovered)
    }
}

extension View {
    func controlMotion(hovered: Bool, pressed: Bool = false) -> some View {
        modifier(ControlMotion(hovered: hovered, pressed: pressed))
    }
}

/// Leave the outgoing page behind immediately, without overlapping two
/// interactive trees. A shallow reveal on the new page keeps text readable.
private struct PageReveal: ViewModifier {
    let value: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let reduced = reduceMotion || reduceMotionOverride
        content.keyframeAnimator(initialValue: 1.0, trigger: value) { page, opacity in
            page.opacity(reduced ? 1 : opacity)
        } keyframes: { _ in
            MoveKeyframe(reduced ? 1.0 : 0.88)
            LinearKeyframe(1.0, duration: MotionTiming.reveal)
        }
    }
}

extension View {
    func pageReveal(on value: String) -> some View {
        modifier(PageReveal(value: value))
    }
}

enum Animations {
    /// Resolves an animation against both SwiftUI's environment value and the
    /// shared AppKit accessibility preference mirrored by AppDelegate.
    static func resolved(_ animation: Animation?, reduceMotion environmentValue: Bool) -> Animation? {
        guard
            !AccessibilityDisplayPreferencePolicy.shouldReduceMotion(
                environmentValue: environmentValue,
                sharedValue: reduceMotionOverride
            )
        else {
            return nil
        }
        return animation
    }

    // MARK: Direct manipulation

    static var pressFeedback: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.press) }
    static var hoverFeedback: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.hover) }
    static var selectionFeedback: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.selection) }
    static var hoverFeedbackDuration: TimeInterval { reduceMotionOverride ? 0 : MotionTiming.hover }
    static var selectionFeedbackDuration: TimeInterval { reduceMotionOverride ? 0 : MotionTiming.selection }

    // MARK: Content and chrome

    /// Loaded image and viewer-content reveal.
    static var imageReveal: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.reveal) }
    /// Directional photo navigation: enough time for a new frame to travel
    /// in from its edge, without feeling like a page transition.
    static var photoNavigation: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.navigation) }
    /// The contextual filmstrip settles a little more gently than photo
    /// navigation because it also makes room for the bottom counter.
    static var filmstripVisibility: Animation? {
        reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.filmstrip)
    }
    /// Density changes reflow thumbnails and therefore use the same restrained
    /// pacing as filmstrip visibility.
    static var filmstripLayout: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.filmstrip) }
    /// Preview target and edge hints are chrome feedback, not content motion.
    static var filmstripPreview: Animation? { selectionFeedback }
    static var filmstripEdgeHint: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.selection) }
    /// Bottom counters and other transient viewer chrome.
    static var chromeVisibility: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.overlay) }
    /// Toasts and persistent status banners use a small translation with no bounce.
    static var transientPresentation: Animation? {
        reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.feedback)
    }
    /// Keep sidebar changes restrained and predictable.
    static var panelTransition: Animation? {
        reduceMotionOverride ? nil : .easeInOut(duration: MotionTiming.panel)
    }
    static var sidebarTransition: Animation? { panelTransition }
    /// Empty-state content enters gently without an iOS-style pop.
    static var emptyStateReveal: Animation? { reduceMotionOverride ? nil : .easeOut(duration: MotionTiming.overlay) }

    // MARK: Spatial continuity

    /// Zoom snaps are critically damped: spatial continuity without overshoot.
    static var zoomSnap: Animation? {
        reduceMotionOverride ? nil : .spring(response: MotionTiming.zoom, dampingFraction: 1.0, blendDuration: 0)
    }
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
