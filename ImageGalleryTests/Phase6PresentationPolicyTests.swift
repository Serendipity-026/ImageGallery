import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct Phase6PresentationPolicyTests {
    @Test func settingsUsesCompactDesktopMetrics() {
        #expect(SettingsLayoutMetrics.minimumContentWidth <= 540)
        #expect(SettingsLayoutMetrics.minimumContentHeight <= 420)
        #expect(SettingsLayoutMetrics.segmentedControlWidth <= 300)
        #expect(SettingsLayoutMetrics.sliderWidth <= 170)
        #expect(SettingsLayoutMetrics.rowSpacing <= 8)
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
        var observedResolvedState: (Bool, Bool)?
        let token = center.addObserver(
            forName: .imageGalleryAccessibilityDisplayPreferencesDidChange,
            object: nil,
            queue: nil
        ) { _ in
            observedResolvedState = (reduceMotionOverride, increaseContrastOverride)
        }
        defer { center.removeObserver(token) }

        AppDelegate().refreshAccessibilityDisplayPreferences(
            systemReduceMotion: true,
            systemIncreaseContrast: true,
            notificationCenter: center
        )

        #expect(observedResolvedState?.0 == true)
        #expect(observedResolvedState?.1 == true)
    }

    @Test func reduceMotionDisablesSharedAnimationTokens() {
        let previous = reduceMotionOverride
        defer { reduceMotionOverride = previous }

        reduceMotionOverride = true
        #expect(Animations.standard == nil)
        #expect(Animations.toolbarHover == nil)
        #expect(Animations.springGentle == nil)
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
        ]

        for key in keys {
            let localized = String(localized: String.LocalizationValue(key), locale: locale)
            #expect(!localized.isEmpty)
            #expect(localized != key)
        }
    }
}
