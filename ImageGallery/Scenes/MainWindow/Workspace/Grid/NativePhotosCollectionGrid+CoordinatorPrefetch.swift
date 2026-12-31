import AppKit
import SwiftUI

nonisolated enum NativeGridPrefetchPolicy {
    static let limit = 12

    // Walk outwards from the leading edge, including when moving up.
    // A jump across several rows should not populate the whole skipped gap.
    static func indices(
        first: Int, last: Int, count: Int, columns: Int, delta: CGFloat, rowHeight: CGFloat
    ) -> [Int] {
        guard first >= 0, first <= last, last < count, delta != 0 else { return [] }
        let rows = abs(delta) >= max(1, rowHeight) ? 1 : 2
        let budget = min(limit, max(1, min(limit, columns)) * rows)
        if delta > 0 {
            return Array(((last + 1)..<count).prefix(budget))
        }
        return Array((0..<first).reversed().prefix(budget))
    }
}

extension NativePhotosCollectionGrid.Coordinator {
        func collectionView(
            _ collectionView: NSCollectionView,
            prefetchItemsAt indexPaths: [IndexPath]
        ) {
            // During scrolling the directional plan owns the bounded queue.
            // AppKit may send a late batch for the previous direction.
            guard directionalPrefetch == nil else { return }
            prefetch(indexPaths: indexPaths)
        }

        func prefetch(indexPaths: [IndexPath]) {
            let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(
                quality: presentation.thumbnailCacheQuality
            )
            for indexPath in indexPaths {
                guard prefetchTasks.count < maximumPrefetchTasks else { break }
                guard orderedIDs.indices.contains(indexPath.item),
                      let photo = photosByID[orderedIDs[indexPath.item]],
                      prefetchTasks[photo.id] == nil,
                      !presentation.unavailablePhotoIDs.contains(photo.id),
                      let priority = ImageLoader.gridPrefetchPriority(for: photo.fileURL, priority: .prefetch),
                      !ThumbnailCache.shared.contains(
                        url: photo.fileURL,
                        maxPixelSize: maxPixelSize,
                        refreshRecency: directionalPrefetch != nil
                      ) else { continue }
                let photoID = photo.id
                let url = photo.fileURL
                prefetchTasks[photoID] = Task(priority: .utility) { [weak self] in
                    _ = await ImageLoader.loadImageAsync(
                        at: url,
                        maxPixelSize: maxPixelSize,
                        priority: priority
                    )
                    guard !Task.isCancelled else { return }
                    self?.prefetchTasks[photoID] = nil
                }
            }
        }

        func installDirectionalPrefetchObservation(for collectionView: NSCollectionView) {
            guard let clipView = collectionView.enclosingScrollView?.contentView,
                  observedClipView !== clipView else { return }
            if let observedClipView {
                NotificationCenter.default.removeObserver(
                    self,
                    name: NSView.boundsDidChangeNotification,
                    object: observedClipView
                )
            }
            observedClipView = clipView
            lastScrollOriginY = clipView.bounds.origin.y
            clipView.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(visibleBoundsDidChange(_:)),
                name: NSView.boundsDidChangeNotification,
                object: clipView
            )
        }

        @objc func visibleBoundsDidChange(_ notification: Notification) {
            let work = PerformanceMetricsRecorder.shared.beginGridWork()
            defer { PerformanceMetricsRecorder.shared.endInterval(work, name: "GridBounds") }
            guard let clipView = notification.object as? NSClipView,
                  let layout,
                  orderedIDs.count > 1 else { return }
            let originY = clipView.bounds.origin.y
            defer { lastScrollOriginY = originY }
            guard let previousY = lastScrollOriginY,
                  abs(originY - previousY) > 2 else { return }

            initialViewportTask?.cancel()

            // The clip view can move before AppKit has recycled the old cells.
            // Use the destination geometry and avoid querying visibleItems on
            // every intermediate scroll event.
            guard let range = layout.visibleRange(in: clipView.bounds),
                  orderedIDs.indices.contains(range.upperBound) else { return }
            let first = range.lowerBound
            let last = range.upperBound
            reportScrollAnchor(at: first)

            let indices = NativeGridPrefetchPolicy.indices(
                first: first, last: last, count: orderedIDs.count,
                columns: layout.resolvedColumnCount ?? 1, delta: originY - previousY,
                rowHeight: layout.itemSize.height
            )
            guard directionalPrefetch != indices else { return }
            directionalPrefetch = indices
            let wanted = Set(indices.map { orderedIDs[$0] })
            for id in prefetchTasks.keys where !wanted.contains(id) {
                prefetchTasks.removeValue(forKey: id)?.cancel()
            }
            prefetch(indexPaths: indices.map { IndexPath(item: $0, section: 0) })
        }

        func reportScrollAnchor(at index: Int) {
            guard orderedIDs.indices.contains(index) else { return }
            let id = orderedIDs[index]
            guard lastReportedScrollAnchorID != id else { return }
            // Publishing a partially visible row is not a request to reveal it.
            // Echoing the ID back through scrollToItems snaps the row into view.
            lastScrolledAnchorID = id
            lastReportedScrollAnchorID = id
            onScrollAnchorChange?(id)
        }

        func collectionView(
            _ collectionView: NSCollectionView,
            cancelPrefetchingForItemsAt indexPaths: [IndexPath]
        ) {
            guard directionalPrefetch == nil else { return }
            for path in indexPaths where orderedIDs.indices.contains(path.item) {
                prefetchTasks.removeValue(forKey: orderedIDs[path.item])?.cancel()
            }
        }

        func cancelAllPrefetches() {
            initialViewportTask?.cancel()
            initialViewportTask = nil
            directionalPrefetch = nil
            prefetchTasks.values.forEach { $0.cancel() }
            prefetchTasks.removeAll(keepingCapacity: true)
        }
}
