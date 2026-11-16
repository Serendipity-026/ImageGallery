import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct Phase6PresentationPolicyTests {
    @Test func settingsUsesWideGroupedDesktopMetrics() {
        #expect(SettingsLayoutMetrics.minimumContentWidth == 680)
        #expect(SettingsLayoutMetrics.minimumContentHeight == 440)
        #expect(SettingsLayoutMetrics.contentWidth == 740)
        #expect(SettingsLayoutMetrics.contentHeight == 480)
        #expect(SettingsLayoutMetrics.formWidth == 684)
        #expect(SettingsLayoutMetrics.segmentedControlWidth == 276)
        #expect(SettingsLayoutMetrics.sliderWidth == 220)
        #expect(SettingsLayoutMetrics.textColumnWidth == 292)
        #expect(SettingsLayoutMetrics.controlColumnWidth == 304)
        #expect(SettingsLayoutMetrics.minimumTextColumnWidth == 200)
        #expect(SettingsLayoutMetrics.minimumControlColumnWidth == 220)
        #expect(SettingsLayoutMetrics.descriptionMaxWidth == 292)
        #expect(SettingsLayoutMetrics.groupTitleLeadingPadding == 14)
        #expect(SettingsLayoutMetrics.groupTitleLeadingPadding == SettingsLayoutMetrics.groupHorizontalPadding)
        #expect(SettingsLayoutMetrics.paneTopPadding == 16)
        #expect(SettingsLayoutMetrics.paneBottomPadding == 20)
        #expect(SettingsLayoutMetrics.rowVerticalPadding == 8)
        #expect(SettingsLayoutMetrics.groupSpacing == 20)
        #expect(SettingsLayoutMetrics.groupTitleSpacing == 10)
        #expect(SettingsLayoutMetrics.rowSpacing == 5)
    }

    @Test func settingsColumnsFitTheMinimumWindowWithoutClipping() {
        let availableWidth = SettingsLayoutMetrics.minimumContentWidth
            - SettingsLayoutMetrics.paneHorizontalPadding * 2
            - SettingsLayoutMetrics.groupHorizontalPadding * 2
        let minimumColumns = SettingsLayoutMetrics.minimumTextColumnWidth
            + SettingsLayoutMetrics.labelToControlSpacing
            + SettingsLayoutMetrics.minimumControlColumnWidth
        #expect(availableWidth >= minimumColumns)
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
        #expect(ThumbnailDensity.allCases.count == 3)
        #expect(ThumbnailDensity.allCases.allSatisfy { !$0.label.isEmpty })
    }
}
