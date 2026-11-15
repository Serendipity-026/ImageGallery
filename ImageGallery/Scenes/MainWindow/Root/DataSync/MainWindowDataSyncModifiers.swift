//
//  MainWindowDataSyncModifiers.swift
//  ImageGallery
//
//  Modifier pipeline for main-window startup, notification handling, and
//  SwiftData snapshot synchronization.
//

import SwiftData
import SwiftUI

extension View {
    func mainWindowDataSync(_ configuration: MainWindowDataSyncConfiguration) -> some View {
        let snapshotSignpost = PerformanceSignposts.beginPhotoIdentitySnapshotBuild()
        let photoIdentitySnapshot = PhotoIdentitySnapshot(photos: configuration.allPhotos)
        PerformanceSignposts.endPhotoIdentitySnapshotBuild(snapshotSignpost)

        return self
            .onAppear {
                Self.syncGridCache(
                    model: configuration.model,
                    allPhotos: configuration.allPhotos,
                    folders: configuration.folders,
                    allTags: configuration.allTags,
                    smartFolders: configuration.smartFolders,
                    photoMetadata: configuration.photoMetadata,
                    albumMemberships: configuration.albumMemberships
                )
            }
            .task(id: photoIdentitySnapshot) {
                await configuration.relationSnapshots.refresh(in: configuration.modelContext)
            }
            .contentStartupTask(
                model: configuration.model,
                modelContext: configuration.modelContext
            )
            .notificationHandlers(
                model: configuration.model,
                filterState: configuration.filterState,
                selection: configuration.selection,
                onSelectionEscape: configuration.onSelectionEscape
            )
            .modelStateSync(
                model: configuration.model,
                allPhotos: configuration.allPhotos,
                photoIdentitySnapshot: photoIdentitySnapshot,
                folders: configuration.folders,
                allTags: configuration.allTags,
                smartFolders: configuration.smartFolders,
                photoMetadata: configuration.photoMetadata,
                albumMemberships: configuration.albumMemberships
            )
    }
}

private extension View {
    func contentStartupTask(
        model: ContentViewModel,
        modelContext: ModelContext
    ) -> some View {
        self.task {
            await Self.onAppearTask(
                model: model,
                modelContext: modelContext
            )
        }
    }
}
