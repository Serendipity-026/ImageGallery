import Foundation
import SwiftUI
import Testing
@testable import ImageGallery

@Suite("Viewer navigation overlay")
@MainActor
struct PhotoNavigationOverlayTests {
    @Test func usesCompactNonIntrusiveMetrics() {
        #expect(PhotoNavigationOverlayMetrics.controlSize == 36)
        #expect(PhotoNavigationOverlayMetrics.controlSize < 56)
        #expect(PhotoNavigationOverlayMetrics.iconSize == 13)
    }

    @Test func restingAndHoveredPresentationHaveClearVisualHierarchy() {
        // Resting chrome stays quiet so it does not compete with the photo;
        // hover is what supplies the explicit affordance. The floor only
        // guards discoverability, not prominence.
        #expect(PhotoNavigationOverlayMetrics.idleChevronOpacity >= 0.5)
        #expect(PhotoNavigationOverlayMetrics.idleChevronOpacity < 0.7)
        #expect(PhotoNavigationOverlayMetrics.idlePlateOpacity > 0)
        #expect(PhotoNavigationOverlayMetrics.emphasizedChevronOpacity > PhotoNavigationOverlayMetrics.idleChevronOpacity)
        #expect(PhotoNavigationOverlayMetrics.emphasizedPlateOpacity > PhotoNavigationOverlayMetrics.idlePlateOpacity)
    }

    @Test func controlsStayAtStableViewerEdges() {
        let container = CGSize(width: 1_600, height: 1_000)

        let previous = PhotoNavigationOverlayLayout.controlCenter(
            isPrevious: true,
            containerSize: container
        )
        let next = PhotoNavigationOverlayLayout.controlCenter(
            isPrevious: false,
            containerSize: container
        )

        #expect(previous.x == 42)
        #expect(next.x == 1_558)
        #expect(previous.y == 500)
        #expect(next.y == 500)
    }

    @Test func endpointAvailabilityRemovesMisleadingActions() {
        let photos = (0..<3).map { index in
            Photo(
                filename: "\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/np404-\(index).jpg"),
                fileSize: 1,
                width: 100,
                height: 100
            )
        }
        let viewModel = PhotoDetailViewModel(photos: photos)

        viewModel.currentIndex = 0
        #expect(!viewModel.canPrev)
        #expect(viewModel.canNext)

        viewModel.currentIndex = 1
        #expect(viewModel.canPrev)
        #expect(viewModel.canNext)

        viewModel.currentIndex = 2
        #expect(viewModel.canPrev)
        #expect(!viewModel.canNext)
    }

    @Test func singlePhotoExposesNoNavigationActions() {
        let photo = Photo(
            filename: "only.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/np404-only.jpg"),
            fileSize: 1,
            width: 100,
            height: 100
        )
        let viewModel = PhotoDetailViewModel(photos: [photo])

        #expect(!viewModel.canPrev)
        #expect(!viewModel.canNext)
    }

    @Test func navigationDirectionsUseAsymmetricSpatialContinuity() {
        let viewModel = PhotoDetailViewModel(photos: [])

        viewModel.prepareNextTransition()
        #expect(viewModel.navTransitionEdge == .trailing)
        #expect(viewModel.navTransitionRemovalEdge == .leading)
        #expect(!viewModel.initialAppear)

        viewModel.preparePreviousTransition()
        #expect(viewModel.navTransitionEdge == .leading)
        #expect(viewModel.navTransitionRemovalEdge == .trailing)
    }
}
