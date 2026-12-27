import CoreGraphics
import Testing
@testable import ImageGallery

struct NativeGridPanelAnchorTests {
    @Test func retainsFractionOfRowAcrossReversals() throws {
        let anchor = try #require(NativeGridPanelAnchor(y: 314, inset: 14, stride: 200, columns: 6))
        #expect(anchor.origin(stride: 160, inset: 14) == 254)
        #expect(anchor.origin(stride: 200, inset: 14) == 314)
    }

    @Test func constrainedOriginDoesNotReplaceOriginalRow() throws {
        var anchor = try #require(NativeGridPanelAnchor(y: 814, inset: 14, stride: 200, columns: 6))
        anchor.lastOrigin = 480
        #expect(anchor.matches(y: 480.5, columns: 6))
        #expect(!anchor.matches(y: 420, columns: 6))
        #expect(!anchor.matches(y: 480, columns: 4))
        #expect(anchor.origin(stride: 200, inset: 14) == 814)
    }

    @MainActor
    @Test func panelEdgesIgnoreOverscrollAndShortContent() {
        let bottom = PanelScrollMemory.Location(offset: 64, maximum: 56)
        #expect(bottom.offset == 56)
        #expect(bottom.atBottom)
        #expect(!PanelScrollMemory.Location(offset: 20, maximum: 56).atBottom)
        #expect(PanelScrollMemory.Location(offset: -10, maximum: 56).offset == 0)
        #expect(!PanelScrollMemory.Location(offset: 0, maximum: -2).atBottom)
    }

    @Test func topInsetsAndUnresolvedGeometryDoNotMove() {
        #expect(NativeGridPanelAnchor(y: 0, inset: 14, stride: 200, columns: 6) == nil)
        #expect(NativeGridPanelAnchor(y: 14, inset: 14, stride: 200, columns: 6) == nil)
        #expect(NativeGridPanelAnchor(y: 314, inset: 14, stride: 0, columns: 6) == nil)
    }
}
