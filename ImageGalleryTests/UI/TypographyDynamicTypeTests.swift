import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

@MainActor
struct TypographyDynamicTypeTests {
    @Test func navigationUsesDistinctWeightForHeadersAndCounts() {
        #expect(Typography.sidebarSectionHeader == Font.caption.weight(.semibold))
        #expect(Typography.sidebarCount == Font.caption.monospacedDigit())
        #expect(Typography.toolbarCountBadge == Font.caption2.weight(.semibold).monospacedDigit())
    }

    @Test func panelRolesPreserveTheirSemanticFonts() {
        #expect(Typography.panelHeading == Font.title2.weight(.semibold))
        #expect(Typography.panelTitle == Font.title3.weight(.semibold))
        #expect(Typography.panelGroupTitle == Font.subheadline.weight(.semibold))
        #expect(Typography.panelFieldLabel == Font.caption)
        #expect(Typography.panelFieldValue == Font.callout)
        #expect(Typography.panelSupporting == Font.caption)
        #expect(Typography.panelAction == Font.callout.weight(.medium))
    }

    @Test func proseAndMetadataKeepTheirIntendedWeights() {
        #expect(Typography.body == Font.body.weight(.medium))
        #expect(Typography.subheadline == Font.subheadline.weight(.medium))
        #expect(Typography.captionMono == Font.caption.weight(.medium).monospacedDigit())
        #expect(Typography.settingsRowDescription == Font.callout)
        #expect(Typography.settingsRowTitle == Font.body.weight(.medium))
    }

    @Test func settingsPreserveScaledSizesAndSelectionWeight() {
        for size: CGFloat in [12, 15, 18] {
            #expect(Typography.settingsSegment(size: size, selected: false) == Font.system(size: size, weight: .regular))
            #expect(Typography.settingsSegment(size: size, selected: true) == Font.system(size: size, weight: .medium))
            #expect(Typography.settingsSectionTitle(size: size) == Font.system(size: size, weight: .semibold))
        }
    }

    @available(macOS 26.0, *)
    @Test func defaultHierarchyResolvesInTheSameEnvironment() {
        let context = EnvironmentValues().fontResolutionContext
        let heading = Typography.panelHeading.resolve(in: context)
        let title = Typography.panelTitle.resolve(in: context)
        let value = Typography.panelFieldValue.resolve(in: context)
        let label = Typography.panelFieldLabel.resolve(in: context)
        #expect(heading.pointSize > title.pointSize)
        #expect(title.pointSize > value.pointSize)
        #expect(value.pointSize > label.pointSize)
        // Compare resolved weights at the same precision as the system font.
        let semibold = Font.body.weight(.semibold).resolve(in: context)
        let regular = Font.body.weight(.regular).resolve(in: context)
        #expect(title.weight == semibold.weight)
        #expect(value.weight == regular.weight)
        #expect(title.weight != value.weight)
    }

    @Test func simplifiedChineseDescriptionsGrowAtNarrowWidths() {
        let insets = SettingsLayoutMetrics.sidebarWidth + 2 * SettingsLayoutMetrics.contentInset
        func rowHeight(_ description: String, window: CGFloat) -> CGFloat {
            let row = SettingsRow(title: "语言", description: description) {
                Text("简体中文").frame(width: SettingsLayoutMetrics.valueWidth)
            }
            .frame(width: window - insets)
            return NSHostingView(rootView: row).fittingSize.height
        }
        let short = "下次启动时生效。"
        let long = String(repeating: "主窗口、设置和菜单将在下次启动时使用所选语言。", count: 3)
        let narrow = SettingsLayoutMetrics.minimumContentWidth
        let standard = SettingsLayoutMetrics.contentWidth
        #expect(rowHeight(long, window: standard) > rowHeight(short, window: standard))
        #expect(rowHeight(long, window: narrow) > rowHeight(long, window: standard))
    }

    @Test func decorativeTokensKeepSystemSize() {
        #expect(Typography.sectionIcon == Font.system(size: 32, weight: .light))
        #expect(Typography.heroBackdropIcon == Font.system(size: 48, weight: .light))
    }
}
