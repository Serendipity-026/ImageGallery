import CoreGraphics
import Testing
@testable import ImageGallery

struct PhotoViewerZoomTests {
    private let intrinsicSize = CGSize(width: 4_000, height: 3_000)
    private let containerSize = CGSize(width: 1_000, height: 500)

    @Test func actualSizeUsesTheInverseFitMultiplier() {
        var state = ZoomState()
        ZoomController.setMode(.actualSize, state: &state)

        let scale = ZoomController.displayScale(
            for: state,
            intrinsicSize: intrinsicSize,
            containerSize: containerSize
        )

        #expect(abs(scale - 6) < 0.001)
    }

    @Test func actualSizeIsNotLimitedByTheCustomZoomMaximum() {
        var state = ZoomState()
        ZoomController.setMode(.actualSize, state: &state)

        let scale = ZoomController.displayScale(
            for: state,
            intrinsicSize: CGSize(width: 20_000, height: 10_000),
            containerSize: CGSize(width: 1_000, height: 500)
        )

        #expect(scale == 20)
    }

    @Test func actualSizeImageCanPanWithinViewportBounds() {
        var state = ZoomState()
        ZoomController.setMode(.actualSize, state: &state)
        let scale = ZoomController.displayScale(
            for: state,
            intrinsicSize: intrinsicSize,
            containerSize: containerSize
        )
        let displayedSize = ZoomController.displayedImageSize(
            intrinsicSize: intrinsicSize,
            containerSize: containerSize,
            displayScale: scale
        )

        let clamped = ZoomController.clampPan(
            offset: CGSize(width: 9_000, height: -9_000),
            imageDisplaySize: displayedSize,
            containerSize: containerSize,
            zoomScale: scale
        )

        #expect(clamped.width == 1_500)
        #expect(clamped.height == -1_250)
    }

    @Test func displayedImageSizeStartsFromFitLayout() {
        let displayedSize = ZoomController.displayedImageSize(
            intrinsicSize: intrinsicSize,
            containerSize: containerSize,
            displayScale: 2
        )

        // Fit image is 666.67 × 500; a 2× custom zoom must be 1333.33 × 1000,
        // rather than using the raw 4000 × 3000 source dimensions for pan bounds.
        #expect(abs(displayedSize.width - (4_000 / 3)) < 0.001)
        #expect(abs(displayedSize.height - 1_000) < 0.001)
    }
}
