import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct Phase6PresentationPolicyTests {
    @Test func settingsUsesWideGroupedDesktopMetrics() {
        #expect(SettingsLayoutMetrics.minimumContentWidth == 620)
        #expect(SettingsLayoutMetrics.minimumContentHeight == 360)
        #expect(SettingsLayoutMetrics.contentWidth == 680)
        #expect(SettingsLayoutMetrics.contentHeight == 360)
        #expect(SettingsLayoutMetrics.formWidth == 624)
        #expect(SettingsLayoutMetrics.segmentedControlWidth == 276)
        #expect(SettingsLayoutMetrics.sliderWidth == 210)
        #expect(SettingsLayoutMetrics.textColumnWidth == 270)
        #expect(SettingsLayoutMetrics.controlColumnWidth == 292)
        #expect(SettingsLayoutMetrics.descriptionMaxWidth == 270)
        #expect(SettingsLayoutMetrics.groupTitleLeadingPadding == 12)
        #expect(SettingsLayoutMetrics.paneTopPadding == 16)
        #expect(SettingsLayoutMetrics.paneBottomPadding == 20)
        #expect(SettingsLayoutMetrics.rowVerticalPadding == 9)
        #expect(SettingsLayoutMetrics.groupSpacing == 18)
        #expect(SettingsLayoutMetrics.groupTitleSpacing == 8)
        #expect(SettingsLayoutMetrics.rowSpacing == 0)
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

        reduceMotionOverride = false
        #expect(Animations.zoomSnap != nil)
        #expect(Animations.resolved(Animations.zoomSnap, reduceMotion: true) == nil)

        reduceMotionOverride = true
        #expect(Animations.press == nil)
        #expect(Animations.hoverFeedback == nil)
        #expect(Animations.selectionFeedback == nil)
        #expect(Animations.imageReveal == nil)
        #expect(Animations.photoNavigation == nil)
        #expect(Animations.chromeVisibility == nil)
        #expect(Animations.transientPresentation == nil)
        #expect(Animations.emptyStateReveal == nil)
        #expect(Animations.zoomSnap == nil)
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
        #expect(!Copy.searchHint.isEmpty)
        #expect(Copy.searchHint.count <= 13)
    }

    @Test func thumbnailDensityMenuExposesEveryNamedPreset() {
        #expect(ThumbnailDensity.allCases.count == 5)
        #expect(ThumbnailDensity.allCases.allSatisfy { !$0.label.isEmpty })
    }
}
