import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct Phase6PresentationPolicyTests {
    @Test func motionTimingAndInterruptedFrames() {
        #expect(MotionTiming.press < MotionTiming.hover)
        #expect(MotionTiming.hover < MotionTiming.selection)
        #expect(MotionTiming.selection < MotionTiming.overlay)
        #expect(MotionTiming.overlay < MotionTiming.panel)
        #expect(MotionTiming.panel < MotionTiming.viewer)
        #expect(MotionTiming.easedProgress(elapsed: -0.01, duration: 0.2) == 0)
        #expect(MotionTiming.easedProgress(elapsed: 0.1, duration: 0.2) == 0.5)
        #expect(MotionTiming.easedProgress(elapsed: 0.35, duration: 0.2) == 1)
        #expect(MotionTiming.easedProgress(elapsed: 0, duration: 0) == 1)
    }

    @Test func settingsKeepsAStableUtilityWindowSize() {
        // The window frame stays fixed across category switches; the Form
        // inside scrolls its own content. Row metrics are now owned by AppKit.
        #expect(SettingsLayoutMetrics.minimumContentWidth == 720)
        #expect(SettingsLayoutMetrics.minimumContentHeight == 480)
        #expect(SettingsLayoutMetrics.contentWidth == 820)
        #expect(SettingsLayoutMetrics.contentHeight == 600)
    }

    @Test func toolbarSearchCanCompressWithoutBecomingUnusable() {
        #expect(ToolbarSearchWidthPolicy.minimum >= 120)
        #expect(ToolbarSearchWidthPolicy.minimum < ToolbarSearchWidthPolicy.ideal)
        #expect(ToolbarSearchWidthPolicy.ideal < ToolbarSearchWidthPolicy.maximum)
        #expect(ToolbarSearchWidthPolicy.maximum <= 260)
    }

    @Test func accessibilityDisplayPolicyPrefersIsolatedTestOverride() {
        #expect(AccessibilityDisplayPreferencePolicy.resolved(systemValue: false, uiTestOverride: true))
        #expect(!AccessibilityDisplayPreferencePolicy.resolved(systemValue: true, uiTestOverride: false))
        #expect(AccessibilityDisplayPreferencePolicy.resolved(systemValue: true, uiTestOverride: nil))
        #expect(
            AccessibilityDisplayPreferencePolicy.shouldReduceMotion(
                environmentValue: false,
                sharedValue: true
            )
        )
    }

    @Test func accessibilityPreferenceRefreshPublishesAfterUpdatingSharedState() {
        let previousReduceMotion = reduceMotionOverride
        let previousIncreaseContrast = increaseContrastOverride
        defer {
            reduceMotionOverride = previousReduceMotion
            increaseContrastOverride = previousIncreaseContrast
        }

        let center = NotificationCenter()
        let observed = ObservedAccessibilityState()
        let token = center.addObserver(
            forName: .imageGalleryAccessibilityDisplayPreferencesDidChange,
            object: nil,
            queue: nil
        ) { _ in
            // The refresh posts synchronously from the main actor.
            MainActor.assumeIsolated {
                observed.resolvedState = (reduceMotionOverride, increaseContrastOverride)
            }
        }
        defer { center.removeObserver(token) }

        AppDelegate().refreshAccessibilityDisplayPreferences(
            systemReduceMotion: true,
            systemIncreaseContrast: true,
            notificationCenter: center
        )

        #expect(observed.resolvedState?.0 == true)
        #expect(observed.resolvedState?.1 == true)
    }

    @Test func reduceMotionDisablesSharedAnimationTokens() {
        let previous = reduceMotionOverride
        defer { reduceMotionOverride = previous }

        reduceMotionOverride = false
        #expect(Animations.zoomSnap != nil)
        #expect(Animations.resolved(Animations.zoomSnap, reduceMotion: true) == nil)

        reduceMotionOverride = true
        #expect(Animations.pressFeedback == nil)
        #expect(Animations.hoverFeedbackDuration == 0)
        #expect(Animations.selectionFeedbackDuration == 0)
        #expect(Animations.panelTransition == nil)
        #expect(Animations.hoverFeedback == nil)
        #expect(Animations.selectionFeedback == nil)
        #expect(Animations.imageReveal == nil)
        #expect(Animations.photoNavigation == nil)
        #expect(Animations.chromeVisibility == nil)
        #expect(Animations.transientPresentation == nil)
        #expect(Animations.emptyStateReveal == nil)
        #expect(Animations.zoomSnap == nil)
    }

    @Test(arguments: ["zh-Hans", "zh-Hant", "en"])
    func phase6CopyHasEverySupportedLocalization(localeIdentifier: String) {
        let locale = Locale(identifier: localeIdentifier)
        let keys = [
            "a11yFilterPanel",
            "a11yOpenPhotoHint",
            "emptyGridHint",
            "filterMinimumRating",
            "menuImportFolder",
            "menuExport",
            "toolbarSelectionRequired",
            "toolbarMoveToRecycleBin",
            "allAlbumsTitle",
            "exportPanelPrompt",
            "markupStrokeThin",
            "relinkPanelMessage",
            "tableColumnPhoto",
            "unavailableOriginalsFound",
            "availableOriginalsRestored",
            "undoRestore",
            "libraryHealthCancelled",
            "libraryHealthRepairCancelled",
            "libraryHealthFailed",
            "libraryHealthRetry",
            "a11yViewerPhotoChanged",
            "a11yLibraryHealthIssuesFound",
            "settingsGroupInterface",
            "settingsGroupDefaultBehavior",
            "settingsGroupFileLocations",
            "settingsGroupMaintenance",
            "settingsGroupDisplay",
            "settingsGroupThumbnails",
        ]

        for key in keys {
            let localized = String(localized: String.LocalizationValue(key), locale: locale)
            #expect(!localized.isEmpty)
            #expect(localized != key)
        }
    }

    @Test func nativeToolbarSearchPlaceholderStaysCompact() {
        #expect(!Copy.Navigation.searchHint.isEmpty)
        #expect(Copy.Navigation.searchHint.count <= 13)
    }

    @Test func thumbnailDensityMenuExposesEveryNamedPreset() {
        #expect(ThumbnailDensity.allCases.count == 5)
        #expect(ThumbnailDensity.allCases.allSatisfy { !$0.label.isEmpty })
    }
}

// Sync discipline: test-only box written and read on the @MainActor test.
private nonisolated final class ObservedAccessibilityState: @unchecked Sendable {
    var resolvedState: (Bool, Bool)?
}
