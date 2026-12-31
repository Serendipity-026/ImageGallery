import AppKit
import SwiftUI

extension NativePhotosCollectionGrid.Coordinator {
        // SwiftUI can update the same destination many times during warmup.
        // Cancel a superseded page even when the user returned to the installed one.
        func acceptPageUpdate(revision: UInt) -> Bool {
            guard let pendingTransitionRevision else { return true }
            guard pendingTransitionRevision != revision else { return false }
            self.pendingTransitionRevision = nil
            pageTransitionTask?.cancel()
            pageTransitionTask = nil
            return true
        }

        func alreadyDisplays(_ photos: [Photo]) -> Bool {
            // Compare live instances without faulting SwiftData properties or
            // allocating another full ID array. A replacement can reuse an ID.
            photos.count == orderedIDs.count && orderedIDs.elementsEqual(photos) { id, photo in
                photosByID[id] === photo
            }
        }

        func shouldStagePageTransition(
            to incomingIDs: [UUID],
            dataSource: NSCollectionViewDiffableDataSource<Section, UUID>?
        ) -> Bool {
            NativePhotoGridPageTransitionPolicy.shouldStage(
                incomingIDs: incomingIDs,
                currentIDs: dataSource?.snapshot().itemIdentifiers
            )
        }

        func stagePageTransition(
            dataMap: NativePhotoGridDataMap,
            revision: UInt,
            presentation: NativePhotoGridPresentation
        ) {
            guard pendingTransitionRevision != revision else { return }
            pageTransitionTask?.cancel()
            pendingTransitionRevision = revision

            let maxPixelSize = ThumbnailRenderConfiguration.cachePixelSize(
                quality: presentation.thumbnailCacheQuality
            )
            let visible = collectionView.flatMap { layout?.visibleRange(in: $0.visibleRect) }
            let primary = NativePhotoGridPageTransitionPolicy.transitionIDs(
                in: dataMap.orderedIDs, target: initialTarget, visible: visible,
                columns: layout?.resolvedColumnCount ?? 0, pixelSize: maxPixelSize
            )
            let surrounding = NativePhotoGridPageTransitionPolicy.cachedSurroundingIDs(
                in: dataMap.orderedIDs, primary: primary, visibleCount: visible?.count ?? 0, pixelSize: maxPixelSize
            )
            func availableURL(_ id: UUID) -> URL? {
                presentation.unavailablePhotoIDs.contains(id) ? nil : dataMap.photosByID[id]?.fileURL
            }
            let firstViewportURLs = primary.compactMap(availableURL)
            let cachedURLs = surrounding.compactMap(availableURL)
            pageTransitionTask = Task(priority: .userInitiated) { [weak self] in
                await withTaskGroup(of: Void.self) { group in
                    group.addTask {
                        await ImageLoader.prefetchThumbnails(
                            urls: firstViewportURLs,
                            maxPixelSize: maxPixelSize,
                            priority: .visible,
                            maximumConcurrentRequests: 4, includeCachedDocuments: true
                        )
                        guard !Task.isCancelled else { return }
                        await ImageLoader.prefetchThumbnails(
                            urls: cachedURLs, maxPixelSize: maxPixelSize,
                            priority: .cachedWarmup, maximumConcurrentRequests: 2,
                            includeCachedDocuments: true
                        )
                    }
                    group.addTask {
                        try? await Task.sleep(
                            nanoseconds: NativePhotoGridPageTransitionPolicy.maximumWarmupNanoseconds
                        )
                    }
                    await group.next()
                    group.cancelAll()
                }
                guard !Task.isCancelled else { return }
                self?.finishPageTransition(
                    dataMap: dataMap,
                    revision: revision,
                    presentation: presentation
                )
            }
        }

        func finishPageTransition(
            dataMap: NativePhotoGridDataMap,
            revision: UInt,
            presentation: NativePhotoGridPresentation
        ) {
            guard pendingTransitionRevision == revision else { return }
            pendingTransitionRevision = nil
            pageTransitionTask = nil
            cancelAllPrefetches()
            install(dataMap: dataMap, revision: revision)
            self.presentation = presentation
            configureLayout()
            layout?.updateItemCount(orderedIDs.count)

            guard let dataSource else { return }
            applySnapshot(to: dataSource)
            synchronizeSelection()
            restoreNativeKeyboardFocusIfNeeded()
        }

        /// Separates the value-snapshot construction cost from AppKit's
        /// diffable data-source commit. At large library sizes the two have
        /// different remedies, so they must remain independently observable.
        func applySnapshot(
            to dataSource: NSCollectionViewDiffableDataSource<Section, UUID>
        ) {
            // A new result set can have the same count with different items.
            (collectionView?.enclosingScrollView as? NativePhotoGridScrollView)?.clearPanelAnchor()
            let recorder = PerformanceMetricsRecorder.shared
            recorder.sampleGridMemory("snapshotStart")
            let buildSignpost = PerformanceSignposts.beginGridSnapshotBuild()
            var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
            snapshot.appendSections([.library])
            snapshot.appendItems(orderedIDs, toSection: .library)
            PerformanceSignposts.endGridSnapshotBuild(buildSignpost)

            let isInitialSnapshot = dataSource.snapshot().numberOfItems == 0
            if isInitialSnapshot, !orderedIDs.isEmpty {
                // Start the exact grid tier before AppKit creates cells. Do not
                // wait for a main-actor turn, or delay applying the snapshot.
                let urls = NativePhotoGridPageTransitionPolicy.viewportIDs(
                    in: orderedIDs, target: initialTarget
                ).compactMap { id in
                    presentation.unavailablePhotoIDs.contains(id) ? nil : photosByID[id]?.fileURL
                }
                let size = ThumbnailRenderConfiguration.cachePixelSize(quality: presentation.thumbnailCacheQuality)
                initialViewportTask?.cancel()
                initialViewportTask = Task.detached(priority: .userInitiated) {
                    await ImageLoader.prefetchThumbnails(
                        urls: urls, maxPixelSize: size, priority: .visible, maximumConcurrentRequests: 2
                    )
                }
            }
            let applySignpost = isInitialSnapshot
                ? PerformanceSignposts.beginGridInitialSnapshotApply()
                : PerformanceSignposts.beginGridSnapshotApply()
            recorder.sampleGridMemory("snapshotBuilt")
            dataSource.apply(snapshot, animatingDifferences: false)
            recorder.sampleGridMemory("snapshotApplied")
            if isInitialSnapshot {
                if !orderedIDs.isEmpty {
                    PerformanceMetricsRecorder.shared.startupMilestone("StartupToGridApply")
                    (collectionView?.enclosingScrollView as? NativePhotoGridScrollView)?.measureScrollingIfRequested()
                }
                PerformanceSignposts.endGridInitialSnapshotApply(applySignpost)
            } else {
                PerformanceSignposts.endGridSnapshotApply(applySignpost)
            }
        }

        func install(dataMap: NativePhotoGridDataMap, revision: UInt) {
            orderedIDs = dataMap.orderedIDs
            photosByID = dataMap.photosByID
            indexByID = nil
            mappedVisiblePhotosRevision = revision
        }

        func index(for identifier: UUID) -> Int? {
            if let indexByID {
                return indexByID[identifier]
            }
            return orderedIDs.firstIndex(of: identifier)
        }

        func indices(for identifiers: Set<UUID>) -> [Int] {
            guard !identifiers.isEmpty else { return [] }
            // Single and small selections are common and are cheaper to look
            // up directly than to retain a 50k-entry reverse index. A large
            // programmatic selection uses the index once rather than doing
            // quadratic linear searches.
            if identifiers.count <= 8 {
                return identifiers.compactMap { orderedIDs.firstIndex(of: $0) }
            }
            if indexByID == nil {
                indexByID = Dictionary(uniqueKeysWithValues: orderedIDs.enumerated().map { ($0.element, $0.offset) })
            }
            guard let indexByID else { return [] }
            return identifiers.compactMap { indexByID[$0] }
        }
}
