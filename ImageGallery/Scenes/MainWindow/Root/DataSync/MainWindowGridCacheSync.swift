//
//  MainWindowGridCacheSync.swift
//  ImageGallery
//
//  SwiftData query snapshots are copied into the window-owned grid model
//  outside body evaluation. Grid revisions provide the explicit refresh path.
//

import SwiftData
import SwiftUI

extension View {
    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil,
        photoMetadata: [PhotoMetadata]? = nil,
        albumMemberships: [PhotoAlbumMembership]? = nil
    ) {
        let signpost = PerformanceSignposts.beginGridSnapshotSync()
        defer { PerformanceSignposts.endGridSnapshotSync(signpost) }

        if let allPhotos {
            model.grid.replaceAllPhotos(allPhotos)
        }
        if let folders {
            model.grid.replaceFolders(folders)
        }
        if let allTags {
            model.grid.allTags = allTags
        }
        if let smartFolders {
            model.grid.smartFoldersCache = smartFolders
        }
        if let photoMetadata {
            model.grid.replaceAllMetadata(photoMetadata)
        }
        if let albumMemberships {
            model.grid.replaceAlbumMemberships(albumMemberships)
        }
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder],
        photoMetadata: [PhotoMetadata],
        albumMemberships: [PhotoAlbumMembership]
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
            .onChange(of: PhotoMetadataIdentitySnapshot(metadata: photoMetadata)) { _, _ in
                Self.syncGridCache(model: model, photoMetadata: photoMetadata)
            }
            .onChange(of: AlbumMembershipIdentitySnapshot(memberships: albumMemberships)) { _, _ in
                Self.syncGridCache(model: model, albumMemberships: albumMemberships)
            }
    }
}

private struct AlbumMembershipIdentitySnapshot: Equatable {
    private let ids: [PersistentIdentifier]

    init(memberships: [PhotoAlbumMembership]) {
        ids = memberships.map(\.persistentModelID)
    }
}

private struct PhotoMetadataIdentitySnapshot: Equatable {
    private let values: [(UUID, Date, Date)]

    init(metadata: [PhotoMetadata]) {
        values = metadata.map { ($0.photoID, $0.capturedAt, $0.updatedAt) }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.values.elementsEqual(rhs.values) { left, right in
            left.0 == right.0 && left.1 == right.1 && left.2 == right.2
        }
    }
}

private struct PhotoIdentitySnapshot: Equatable {
    private let ids: [PersistentIdentifier]

    init(photos: [Photo]) {
        // SwiftData's persistent identifier is already the query membership
        // identity and does not fault each Photo merely to read its UUID
        // attribute. This keeps repeated root-view evaluations cheap at 50k.
        ids = photos.map(\.persistentModelID)
    }
}
