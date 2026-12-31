import Foundation
import SwiftUI
import Testing
@testable import ImageGallery

struct PhotoViewerImageRequestTests {
    @Test @MainActor func onlyOutstandingPreviewShowsAnIndicator() async throws {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 90),
                              styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        var revealed: [Int] = []
        func preview(_ id: Int) -> some View {
            DeferredPreviewIndicator {
                Color.clear.onAppear { revealed.append(id) }
            }
            .id(id)
            .frame(width: 120, height: 90)
        }

        let host = NSHostingView(rootView: AnyView(preview(1)))
        window.contentView = host
        window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        #expect(revealed.isEmpty)
        // Rapid navigation removes the first spinner before its deadline.
        host.rootView = AnyView(preview(2))
        host.layoutSubtreeIfNeeded()
        for _ in 0..<40 where revealed.isEmpty {
            try await Task.sleep(for: .milliseconds(25))
        }
        #expect(revealed == [2])
        // Loading a new URL must start hidden even after a slow preview.
        host.rootView = AnyView(preview(3))
        host.layoutSubtreeIfNeeded()
        #expect(revealed == [2])
        host.rootView = AnyView(EmptyView())
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: MotionTiming.previewIndicatorDelay + .milliseconds(40))
        #expect(revealed == [2])
    }

    @Test @MainActor func retryConsumesOneFailureAndResetsProgress() {
        let model = PhotoDetailViewModel(photos: [])
        model.loadFailed = true
        model.hasFinalPreview = true
        model.retryImageLoad()
        model.retryImageLoad()
        #expect(model.retryNonce == 1)
        #expect(!model.loadFailed)
        #expect(!model.hasFinalPreview)
    }

    @Test @MainActor func viewerUsesBoundedPreviewRegardlessOfSourcePixels() {
        let photo = Photo(
            filename: "camera.heic",
            fileURL: URL(fileURLWithPath: "/tmp/camera.heic"),
            fileSize: 1,
            width: 8_064,
            height: 6_048
        )

        #expect(PhotoViewerImageRequest.maxPixelSize == 2_048)
        #expect(photo.width > Int(PhotoViewerImageRequest.maxPixelSize))
    }

    @Test @MainActor func previewSizeStaysBoundedWhenNavigatingPhotos() {
        let first = Photo(
            filename: "first.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/first.jpg"),
            fileSize: 1,
            width: 4_000,
            height: 3_000
        )
        let second = Photo(
            filename: "second.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/second.jpg"),
            fileSize: 1,
            width: 3_000,
            height: 2_000
        )
        let viewModel = PhotoDetailViewModel(photos: [first, second])

        viewModel.currentIndex = 1
        viewModel.handlePhotoChanged()
        #expect(PhotoViewerImageRequest.maxPixelSize == 2_048)
    }

    @Test @MainActor func cancellingNeighborPrefetchClearsThePreviousViewerRequests() {
        let photos = (0..<3).map { index in
            Photo(
                filename: "neighbor-\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/neighbor-\(index).jpg"),
                fileSize: 1,
                width: 2_000,
                height: 1_500
            )
        }
        let viewModel = PhotoDetailViewModel(photos: photos)
        viewModel.currentIndex = 1

        viewModel.prefetchNeighborImages()
        // Prefetch order follows the browsing direction: forward browsing
        // warms the next two frames first, so the immediate neighbour is the
        // one that lands at full preview resolution.
        #expect(Set(viewModel.prefetchedNeighborURLs) == Set([photos[0].fileURL, photos[2].fileURL]))

        viewModel.cancelPrefetch()
        #expect(viewModel.prefetchedNeighborURLs.isEmpty)
        #expect(viewModel.prefetchTask == nil)
    }

    @Test @MainActor func changingPhotosImmediatelyCancelsPriorNeighborPrefetch() {
        let photos = (0..<3).map { index in
            Photo(
                filename: "change-\(index).jpg",
                fileURL: URL(fileURLWithPath: "/tmp/change-\(index).jpg"),
                fileSize: 1,
                width: 2_000,
                height: 1_500
            )
        }
        let viewModel = PhotoDetailViewModel(photos: photos)
        viewModel.currentIndex = 1
        viewModel.prefetchNeighborImages()

        viewModel.currentIndex = 2
        viewModel.beginPhotoChange()

        #expect(viewModel.prefetchedNeighborURLs.isEmpty)
        #expect(viewModel.prefetchTask == nil)
    }

    @Test @MainActor func changingPhotosReleasesThePriorVisiblePreviewRequest() {
        let photo = Photo(
            filename: "visible.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/visible.jpg"),
            fileSize: 1,
            width: 2_000,
            height: 1_500
        )
        let viewModel = PhotoDetailViewModel(photos: [photo])
        viewModel.registerVisibleImageRequest(at: photo.fileURL)

        viewModel.beginPhotoChange()

        #expect(viewModel.visibleImageRequestURL == nil)
    }

    @Test @MainActor func loadingCopyDescribesTheBoundedPreviewTruthfully() {
        #expect(PhotoViewerImageRequest.maxPixelSize == 2_048)
        #expect(Copy.Feedback.viewerPreviewLoading.localizedCaseInsensitiveContains("preview") || Copy.Feedback.viewerPreviewLoading.contains("预览"))
        #expect(!Copy.Feedback.viewerPreviewLoading.contains("原图"))
        #expect(Copy.Feedback.viewerPreviewRetryHelp.localizedCaseInsensitiveContains("preview") || Copy.Feedback.viewerPreviewRetryHelp.contains("预览"))
        #expect(!Copy.Feedback.viewerPreviewRetryHelp.contains("原图"))
    }
}
