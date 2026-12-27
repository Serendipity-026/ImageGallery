import AppKit
import SwiftUI

extension NativePhotosCollectionGrid.Coordinator {
        func collectionView(
            _ collectionView: NSCollectionView,
            prefetchItemsAt indexPaths: [IndexPath]
        ) {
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
                      ThumbnailCache.shared.get(
                        url: photo.fileURL,
                        maxPixelSize: maxPixelSize
                      ) == nil else { continue }
                let photoID = photo.id
                let url = photo.fileURL
                prefetchPixelSizes[photoID] = maxPixelSize
                prefetchTasks[photoID] = Task(priority: .utility) { [weak self] in
                    _ = await ImageLoader.loadImageAsync(
                        at: url,
                        maxPixelSize: maxPixelSize,
                        priority: .prefetch
                    )
                    guard !Task.isCancelled else { return }
                    self?.prefetchTasks[photoID] = nil
                    self?.prefetchPixelSizes[photoID] = nil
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
            guard let clipView = notification.object as? NSClipView,
                  let collectionView,
                  orderedIDs.count > 1 else { return }
            let originY = clipView.bounds.origin.y
            defer { lastScrollOriginY = originY }
            guard let previousY = lastScrollOriginY,
                  abs(originY - previousY) > 2 else { return }

            scheduleViewerWarmup()

            let visibleIndices = collectionView.visibleItems().compactMap { item -> Int? in
                collectionView.indexPath(for: item)?.item
            }
            guard let first = visibleIndices.min(), let last = visibleIndices.max() else { return }

            reportScrollAnchor(at: first)

            let lookAhead = 16
            let indices: [Int]
            if originY > previousY {
                indices = Array((last + 1)..<min(orderedIDs.count, last + 1 + lookAhead))
            } else {
                indices = Array(max(0, first - lookAhead)..<first)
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
            for indexPath in indexPaths {
                guard orderedIDs.indices.contains(indexPath.item),
                      let photo = photosByID[orderedIDs[indexPath.item]],
                      let maxPixelSize = prefetchPixelSizes[photo.id] else { continue }
                prefetchTasks.removeValue(forKey: photo.id)?.cancel()
                prefetchPixelSizes[photo.id] = nil
                ImageLoader.cancelThumbnailPrefetch(
                    at: photo.fileURL,
                    maxPixelSize: maxPixelSize
                )
            }
        }

        func cancelAllPrefetches() {
            let requests = prefetchPixelSizes.compactMap { photoID, maxPixelSize in
                photosByID[photoID].map { ($0.fileURL, maxPixelSize) }
            }
            prefetchTasks.values.forEach { $0.cancel() }
            prefetchTasks.removeAll(keepingCapacity: true)
            prefetchPixelSizes.removeAll(keepingCapacity: true)
            for (url, maxPixelSize) in requests {
                ImageLoader.cancelThumbnailPrefetch(at: url, maxPixelSize: maxPixelSize)
            }
        }
}
