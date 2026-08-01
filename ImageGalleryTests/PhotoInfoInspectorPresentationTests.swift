import Foundation
import Testing
@testable import ImageGallery

@Suite("Native photo information inspector")
@MainActor
struct PhotoInfoInspectorPresentationTests {
    @Test func splitInspectorWidthContractIsOrderedAndBounded() {
        #expect(PhotoInfoInspectorMetrics.minimumWidth == 280)
        #expect(PhotoInfoInspectorMetrics.idealWidth == 300)
        #expect(PhotoInfoInspectorMetrics.maximumWidth == 340)
        #expect(PhotoInfoInspectorMetrics.labelWidth == 72)
        #expect(PhotoInfoInspectorMetrics.rowSpacing == 8)
        #expect(PhotoInfoInspectorMetrics.sectionSpacing == 16)
        #expect(PhotoInfoInspectorMetrics.minimumWidth < PhotoInfoInspectorMetrics.idealWidth)
        #expect(PhotoInfoInspectorMetrics.idealWidth < PhotoInfoInspectorMetrics.maximumWidth)
    }

    @Test func viewerFocusesTheDetailWithoutChangingTheLibrarySidebarPreference() {
        #expect(
            ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .library,
                librarySidebarShown: true,
                viewerSidebarPresented: false
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .library,
                librarySidebarShown: false,
                viewerSidebarPresented: false
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .viewer,
                librarySidebarShown: true,
                viewerSidebarPresented: false
            )
        )
        #expect(
            ViewerSidebarPresentationPolicy.shouldShowSidebar(
                contentMode: .viewer,
                librarySidebarShown: false,
                viewerSidebarPresented: true
            )
        )
        #expect(
            !ViewerSidebarPresentationPolicy.persistsVisibilityChanges(
                contentMode: .viewer
            )
        )
        #expect(
            ViewerSidebarPresentationPolicy.persistsVisibilityChanges(
                contentMode: .library
            )
        )
    }

    @Test func toggleAndExplicitOpenShareOnePresentationState() {
        let viewModel = PhotoDetailViewModel(photos: [])

        #expect(!viewModel.isInspectorOpen)
        viewModel.toggleInspector()
        #expect(viewModel.isInspectorOpen)
        viewModel.toggleInspector()
        #expect(!viewModel.isInspectorOpen)
        viewModel.openInspector()
        #expect(viewModel.isInspectorOpen)
    }

    @Test func photoNavigationKeepsTheInspectorOpen() {
        let photos = (0..<2).map { index in
            Photo(
                filename: "\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/np405-\(index).jpg"),
                fileSize: 1,
                width: 100,
                height: 100
            )
        }
        let viewModel = PhotoDetailViewModel(photos: photos)
        viewModel.openInspector()

        viewModel.currentIndex = 1
        viewModel.handlePhotoChanged()

        #expect(viewModel.isInspectorOpen)
        #expect(viewModel.currentPhotoID == photos[1].id)
    }
}
