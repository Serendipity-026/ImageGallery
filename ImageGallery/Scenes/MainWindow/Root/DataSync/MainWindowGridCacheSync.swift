//
//  MainWindowGridCacheSync.swift
//  ImageGallery
//
//  SwiftData query snapshots are copied into the grid model outside body
//  evaluation, then the grid refresh is debounced through one shared pipeline.
//

import Foundation
import SwiftUI

@MainActor
private final class GridDebounceStorage {
    static let shared = GridDebounceStorage()
    var task: Task<Void, Never>?
    private init() {}
}

extension View {
    @MainActor
    static func postGridChanged() {
        GridDebounceStorage.shared.task?.cancel()
        GridDebounceStorage.shared.task = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: .gridModelDidChange, object: nil)
        }
    }

    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil
    ) {
        let signpost = PerformanceSignposts.beginGridSnapshotSync()
        defer { PerformanceSignposts.endGridSnapshotSync(signpost) }

        if let allPhotos {
            model.grid.replaceAllPhotos(allPhotos)
        }
        if let folders {
            model.grid.folders = folders
        }
        if let allTags {
            model.grid.allTags = allTags
        }
        if let smartFolders {
            model.grid.smartFoldersCache = smartFolders
        }
        Self.postGridChanged()
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder]
    ) -> some View {
        let snapshotSignpost = PerformanceSignposts.beginPhotoIdentitySnapshotBuild()
        let photoSnapshot = PhotoIdentitySnapshot(photos: allPhotos)
        PerformanceSignposts.endPhotoIdentitySnapshotBuild(snapshotSignpost)
        return self
            .onChange(of: photoSnapshot) { _, _ in
                // Query membership is observed by stable identity. In-place
                // metadata edits use the explicit `invalidatePhotoData()`
                // contract at their mutation boundary, avoiding a full deep
                // copy of every photo on each root-view evaluation.
                Self.syncGridCache(model: model, allPhotos: allPhotos)
                if AppRuntimeEnvironment.shouldOpenUITestFixtureViewer(),
                   model.grid.immersivePhotoID == nil,
                   let firstPhoto = model.grid.visiblePhotos.first {
                    model.grid.enterImmersive(firstPhoto)
                }
            }
            .onChange(of: folders) { _, new in
                Self.syncGridCache(model: model, folders: new)
            }
            .onChange(of: allTags) { _, new in
                Self.syncGridCache(model: model, allTags: new)
            }
            .onChange(of: smartFolders) { _, new in
                Self.syncGridCache(model: model, smartFolders: new)
            }
    }
}

private struct PhotoIdentitySnapshot: Equatable {
    private let ids: [UUID]

    init(photos: [Photo]) {
        ids = photos.map(\.id)
    }
}
