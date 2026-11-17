import Testing
@testable import ImageGallery

/// Space is the Quick Look toggle key on every browsing surface. These tests
/// pin the decision independent of AppKit so the "press again to close" half of
/// the gesture cannot regress behind a live panel.
struct QuickLookTogglePolicyTests {
    @Test func visiblePanelClosesEvenWithoutSelectedItems() {
        // The selection may have been cleared while previewing; Space must
        // still be able to put the panel away.
        for hasItems in [true, false] {
            #expect(
                QuickLookTogglePolicy.action(
                    isPanelVisible: true,
                    hasPreviewItems: hasItems
                ) == .dismiss
            )
        }
    }

    @Test func hiddenPanelWithItemsOpens() {
        #expect(
            QuickLookTogglePolicy.action(
                isPanelVisible: false,
                hasPreviewItems: true
            ) == .present
        )
    }

    @Test func hiddenPanelWithoutItemsIsIgnored() {
        // Preserves the old "Space does nothing on an empty selection" rule.
        #expect(
            QuickLookTogglePolicy.action(
                isPanelVisible: false,
                hasPreviewItems: false
            ) == .ignore
        )
    }

    @Test func allFourStatesResolveToExactlyOneAction() {
        let cases: [(Bool, Bool, QuickLookToggleAction)] = [
            (true, true, .dismiss),
            (true, false, .dismiss),
            (false, true, .present),
            (false, false, .ignore),
        ]
        for (visible, hasItems, expected) in cases {
            #expect(
                QuickLookTogglePolicy.action(
                    isPanelVisible: visible,
                    hasPreviewItems: hasItems
                ) == expected
            )
        }
    }
}
