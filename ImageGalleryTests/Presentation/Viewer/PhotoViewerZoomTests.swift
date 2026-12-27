import CoreGraphics
import AppKit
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

    @Test func renderTransformKeepsFitAndFirstCustomZoomOnOneScalePath() {
        let fit = ZoomState()
        var firstZoom = ZoomState()
        ZoomController.setMode(.custom, state: &firstZoom, customScale: 1.25)

        #expect(
            ZoomController.renderScale(
                for: fit,
                intrinsicSize: intrinsicSize,
                containerSize: containerSize
            ) == 1
        )
        #expect(
            ZoomController.renderScale(
                for: firstZoom,
                intrinsicSize: intrinsicSize,
                containerSize: containerSize
            ) == 1.25
        )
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

    @Test(arguments: [
        CGPoint(x: 350, y: 150),
        CGPoint(x: 500, y: 250),
        CGPoint(x: 650, y: 350),
    ])
    func doubleClickZoomKeepsTheClickedImagePointStable(localLocation: CGPoint) {
        let localSize = CGSize(width: 1_000, height: 500)
        let newZoom: CGFloat = 6
        let centeredLocation = ZoomController.centeredZoomLocation(localLocation, in: localSize)
        let pan = ZoomController.anchoredPanOffset(
            oldZoom: 1,
            newZoom: newZoom,
            localLocation: localLocation,
            localSize: localSize,
            currentPanOffset: .zero,
            imageDisplaySize: CGSize(width: 4_000, height: 3_000),
            containerSize: localSize
        )

        let anchorBefore = centeredLocation
        let anchorAfter = CGPoint(
            x: (centeredLocation.x - pan.width) / newZoom,
            y: (centeredLocation.y - pan.height) / newZoom
        )

        #expect(abs(anchorBefore.x - anchorAfter.x) < 0.001)
        #expect(abs(anchorBefore.y - anchorAfter.y) < 0.001)
    }

    @Test func pointAnchoredZoomClampsAtImageEdges() {
        let pan = ZoomController.anchoredPanOffset(
            oldZoom: 1,
            newZoom: 6,
            localLocation: .zero,
            localSize: CGSize(width: 1_000, height: 500),
            currentPanOffset: .zero,
            imageDisplaySize: CGSize(width: 4_000, height: 3_000),
            containerSize: CGSize(width: 1_000, height: 500)
        )

        #expect(pan.width == 1_500)
        #expect(pan.height == 1_250)
    }

    @Test @MainActor func changingPhotosClearsStaleFrameBeforeReplacementIsReady() {
        let firstID = UUID()
        let secondID = UUID()
        let firstURL = URL(fileURLWithPath: "/tmp/first.jpg")
        let secondURL = URL(fileURLWithPath: "/tmp/second.jpg")
        let viewModel = PhotoDetailViewModel(photos: [])
        viewModel.loadedImage = NSImage(size: CGSize(width: 1_200, height: 800))
        viewModel.loadedImagePhotoID = firstID
        viewModel.loadedImageSourceURL = firstURL

        viewModel.prepareImageLoad(for: secondID, sourceURL: secondURL)

        // A selection change clears stale pixels synchronously so the title
        // and toolbar never act on the previously displayed photo.
        #expect(viewModel.loadedImage == nil)
        #expect(viewModel.loadedImagePhotoID == nil)
        #expect(viewModel.loadedImageSourceURL == nil)
        #expect(!viewModel.loadFailed)
        #expect(!viewModel.hasFinalPreview)
    }

    @Test @MainActor func changingPhotosPreservesPanUntilTheReplacementTransition() {
        let viewModel = PhotoDetailViewModel(photos: [])
        viewModel.zoomState.mode = .custom
        viewModel.zoomState.scale = 2
        viewModel.zoomState.panOffset = CGSize(width: 180, height: -120)

        viewModel.beginPhotoChange()

        #expect(viewModel.zoomState.panOffset == CGSize(width: 180, height: -120))

        viewModel.handlePhotoChanged()

        #expect(viewModel.zoomState.panOffset == .zero)
    }

    @Test @MainActor func metadataSnapshotRefreshKeepsTheCurrentZoomedPosition() {
        let photo = Photo(
            filename: "current.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/current.jpg"),
            fileSize: 1,
            width: 2_000,
            height: 1_500
        )
        let viewModel = PhotoDetailViewModel(photos: [photo])
        viewModel.zoomState.mode = .custom
        viewModel.zoomState.scale = 2
        viewModel.zoomState.panOffset = CGSize(width: 160, height: -80)

        viewModel.updatePhotosSnapshot([photo])

        #expect(viewModel.currentPhotoID == photo.id)
        #expect(viewModel.zoomState.panOffset == CGSize(width: 160, height: -80))
    }

    @Test @MainActor func viewportResizeClampsZoomedPanWithoutChangingZoomMode() {
        let viewModel = PhotoDetailViewModel(photos: [])
        viewModel.loadedImage = NSImage(size: CGSize(width: 4_000, height: 3_000))
        viewModel.zoomState.mode = .custom
        viewModel.zoomState.scale = 2
        viewModel.zoomState.panOffset = CGSize(width: 900, height: -900)

        viewModel.updateViewportSize(CGSize(width: 1_000, height: 500))

        #expect(viewModel.zoomState.mode == .custom)
        #expect(abs(viewModel.zoomState.panOffset.width - (500 / 3)) < 0.001)
        #expect(viewModel.zoomState.panOffset.height == -250)
    }

    @Test @MainActor func previewRequestStaysStableWhileViewportShrinksAndGrows() async throws {
        let viewModel = PhotoDetailViewModel(photos: [])
        viewModel.updateViewportSize(CGSize(width: 1_280, height: 850))
        #expect(viewModel.viewerPreviewPixelSize == 2_560)
        viewModel.loadedImage = NSImage(size: CGSize(width: 2_560, height: 1_700))

        viewModel.updateViewportSize(CGSize(width: 960, height: 850))
        #expect(viewModel.viewerPreviewPixelSize == 2_560)
        viewModel.updateViewportSize(CGSize(width: 1_500, height: 850))
        #expect(viewModel.viewerPreviewPixelSize == 2_560)
        viewModel.updateViewportSize(CGSize(width: 960, height: 850))
        try await Task.sleep(for: .milliseconds(350))
        #expect(viewModel.viewerPreviewPixelSize == 2_560)

        viewModel.updateViewportSize(CGSize(width: 1_500, height: 850))
        try await Task.sleep(for: .milliseconds(350))
        #expect(viewModel.viewerPreviewPixelSize == 3_072)
    }


    @Test @MainActor func continuousZoomKeepsFeedbackCurrentUntilSelectionChanges() {
        let model = PhotoDetailViewModel(photos: [])
        model.setZoomScale(2)
        #expect(model.zoomFeedbackText == nil)
        model.zoomIn()
        for _ in 0..<50 {
            model.setZoomScale(8)
            #expect(model.zoomFeedbackText == "800%")
            model.setZoomScale(1.05)
            #expect(model.zoomFeedbackText == "105%")
        }
        model.beginPhotoChange()
        #expect(model.zoomFeedbackText == nil)
        #expect(model.zoomFeedbackTask == nil)
        #expect(model.chromeZoomScale == 1.05)
    }

    @Test @MainActor func zoomingOutBoundsPanAndActualSizeTracksGeometry() {
        let model = PhotoDetailViewModel(photos: [])
        model.loadedImage = NSImage(size: intrinsicSize)
        model.updateViewportSize(containerSize)
        model.actualSize()
        #expect(model.chromeZoomScale == 6)
        model.updateViewportSize(CGSize(width: 1_000, height: 750))
        #expect(model.chromeZoomScale == 4)
        model.zoomState.panOffset = CGSize(width: 900, height: -900)
        model.setZoomScale(1.2)
        #expect(model.zoomState.panOffset == CGSize(width: 100, height: -75))
        model.cancelZoomFeedbackTask()
        model.cancelViewerImageRequests()
    }

    @Test @MainActor func zoomFeedbackAlwaysDescribesTheCurrentViewerScale() {
        let viewModel = PhotoDetailViewModel(photos: [])
        viewModel.zoomIn()
        #expect(viewModel.zoomFeedbackText == "125%")

        viewModel.resetZoom()
        #expect(viewModel.zoomFeedbackText == "Fit")

        viewModel.actualSize()
        #expect(viewModel.zoomFeedbackText == "1:1")
    }
}
