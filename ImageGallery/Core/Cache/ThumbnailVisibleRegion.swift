import CoreGraphics
import Foundation

/// Pure geometry used to keep speculative thumbnail work close to the part of
/// a grid that the user can actually reach next.
struct ThumbnailVisibleRegion: Equatable {
    let itemCount: Int
    let columns: Int
    let rowHeight: CGFloat
    let contentTopInset: CGFloat

    func prefetchIndices(in visibleRect: CGRect, bufferRows: Int = 2) -> [Int] {
        guard itemCount > 0, columns > 0, rowHeight > 0 else { return [] }
        let visibleRows = rows(intersecting: visibleRect)
        guard !visibleRows.isEmpty else { return [] }

        let rowCount = Int(ceil(Double(itemCount) / Double(columns)))
        let lower = max(0, visibleRows.lowerBound - bufferRows)
        let upper = min(rowCount, visibleRows.upperBound + bufferRows)
        let visibleIndices = indexRange(forRows: visibleRows)
        let extendedIndices = indexRange(forRows: lower..<upper)
        return extendedIndices.filter { !visibleIndices.contains($0) }
    }

    private func rows(intersecting rect: CGRect) -> Range<Int> {
        let rowCount = Int(ceil(Double(itemCount) / Double(columns)))
        let first = max(0, Int(floor((rect.minY - contentTopInset) / rowHeight)))
        let last = min(rowCount, Int(ceil((rect.maxY - contentTopInset) / rowHeight)))
        return min(first, last)..<max(first, last)
    }

    private func indexRange(forRows rows: Range<Int>) -> Range<Int> {
        let lower = min(itemCount, rows.lowerBound * columns)
        let upper = min(itemCount, rows.upperBound * columns)
        return lower..<upper
    }
}

@MainActor
final class ThumbnailVisibleRegionPrefetcher {
    private var region: ThumbnailVisibleRegion?
    private var urls: [URL] = []
    private var photoRevision: UInt?
    private var maxPixelSize: CGFloat = 0
    private var configuration: Configuration?
    private var previousIndices: [Int] = []
    private var lastVisibleRect: CGRect?
    private var task: Task<Void, Never>?

    deinit {
        task?.cancel()
    }

    func configure(
        region: ThumbnailVisibleRegion,
        photos: [Photo],
        photoRevision: UInt,
        maxPixelSize: CGFloat
    ) {
        let sourcesChanged = self.photoRevision != photoRevision
        if sourcesChanged {
            urls = photos.map(\.fileURL)
            self.photoRevision = photoRevision
        }

        let configuration = Configuration(region: region, maxPixelSize: maxPixelSize)
        guard sourcesChanged || self.configuration != configuration else { return }

        self.region = region
        self.maxPixelSize = maxPixelSize
        self.configuration = configuration
        previousIndices = []
        PerformanceSignposts.thumbnailPrefetchConfigured()
        if let lastVisibleRect {
            visibleRectDidChange(lastVisibleRect)
        }
    }

    /// Called directly by the AppKit scroll observer. It intentionally keeps
    /// scroll position outside SwiftUI state, preventing a full hosting view
    /// replacement for every wheel event.
    func visibleRectDidChange(_ rect: CGRect) {
        lastVisibleRect = rect
        guard let region else { return }
        let indices = region.prefetchIndices(in: rect)
        guard indices != previousIndices else { return }
        previousIndices = indices
        task?.cancel()
        let requestURLs = indices.compactMap { urls.indices.contains($0) ? urls[$0] : nil }
        let maxPixelSize = maxPixelSize
        task = Task(priority: .utility) {
            await ImageLoader.prefetchThumbnails(
                urls: requestURLs,
                maxPixelSize: maxPixelSize,
                maximumConcurrentRequests: 2
            )
        }
    }

    private struct Configuration: Equatable {
        let region: ThumbnailVisibleRegion
        let maxPixelSize: CGFloat
    }
}
