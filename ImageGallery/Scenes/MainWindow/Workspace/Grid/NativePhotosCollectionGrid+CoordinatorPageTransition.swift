import AppKit
import SwiftUI

extension NativePhotosCollectionGrid.Coordinator {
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
            // A first viewport covers the common initial page without turning a
            // navigation action into a long all-page decode.
            let firstViewportURLs = dataMap.orderedIDs.prefix(
                NativePhotoGridPageTransitionPolicy.firstViewportPhotoLimit
            ).compactMap {
                dataMap.photosByID[$0]?.fileURL
            }
            pageTransitionTask = Task(priority: .userInitiated) { [weak self] in
                await withTaskGroup(of: Void.self) { group in
                    group.addTask {
                        await ImageLoader.prefetchThumbnails(
                            urls: firstViewportURLs,
                            maxPixelSize: maxPixelSize,
                            priority: .visible,
                            maximumConcurrentRequests: 4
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
            let buildSignpost = PerformanceSignposts.beginGridSnapshotBuild()
            var snapshot = NSDiffableDataSourceSnapshot<Section, UUID>()
            snapshot.appendSections([.library])
            snapshot.appendItems(orderedIDs, toSection: .library)
            PerformanceSignposts.endGridSnapshotBuild(buildSignpost)

            let isInitialSnapshot = dataSource.snapshot().numberOfItems == 0
            let applySignpost = isInitialSnapshot
                ? PerformanceSignposts.beginGridInitialSnapshotApply()
                : PerformanceSignposts.beginGridSnapshotApply()
            dataSource.apply(snapshot, animatingDifferences: false)
            if isInitialSnapshot {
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
