//
//  MainWindowGridCacheSync.swift
//  ImageGallery
//
//  SwiftData query snapshots are copied into the window-owned grid model
//  outside body evaluation. Grid revisions provide the explicit refresh path.
//

import SwiftData
import SwiftUI
import os

extension View {
    @MainActor
    static func syncGridCache(
        model: ContentViewModel,
        allPhotos: [Photo]? = nil,
        folders: [Folder]? = nil,
        allTags: [Tag]? = nil,
        smartFolders: [SmartFolder]? = nil,
        photoMetadata: [PhotoMetadataSnapshot]? = nil,
        albumMemberships: [PhotoAlbumMembershipSnapshot]? = nil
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
            model.grid.sidebarEntityCache.smartFolders = smartFolders
        }
        if let photoMetadata, let albumMemberships {
            model.grid.replaceRelationSnapshots(
                metadata: photoMetadata,
                memberships: albumMemberships
            )
        } else if photoMetadata != nil || albumMemberships != nil {
            // Metadata and album links are two parts of the same filter and
            // overview contract. Do not publish only one fresh query result:
            // that would mix it with the other relation's stale snapshot.
            // Retaining the last complete pair keeps the gallery coherent and
            // leaves an actionable diagnostic for any future caller.
            Logger.swiftData.error("Main-window relation sync received an incomplete snapshot pair; retaining prior relation state")
        }
    }

    @discardableResult
    func modelStateSync(
        model: ContentViewModel,
        allPhotos: [Photo],
        photoIdentitySnapshot: PhotoIdentitySnapshot,
        folders: [Folder],
        allTags: [Tag],
        smartFolders: [SmartFolder],
        photoMetadata: [PhotoMetadataSnapshot],
        albumMemberships: [PhotoAlbumMembershipSnapshot]
    ) -> some View {
        return self
            .onChange(of: photoIdentitySnapshot) { _, _ in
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
            .onChange(of: GridRelationSnapshotIdentity(
                metadata: photoMetadata,
                memberships: albumMemberships
            )) { _, _ in
                // Relation snapshots are fetched together. Apply them in one
                // grid revision so a 50k window does not rebuild once for
                // metadata and again for the matching album links.
                Self.syncGridCache(
                    model: model,
                    photoMetadata: photoMetadata,
                    albumMemberships: albumMemberships
                )
            }
    }
}

/// Stable query membership used by both relation refresh and grid state sync.
/// It is built once per root update so a large library does not allocate the
/// same persistent-ID array independently for two modifier identities.
struct PhotoIdentitySnapshot: Equatable {
    private let ids: [PersistentIdentifier]

    init(photos: [Photo]) {
        // SwiftData's persistent identifier is already the query membership
        // identity and does not fault each Photo merely to read its UUID
        // attribute. This keeps repeated root-view evaluations cheap at 50k.
        ids = photos.map(\.persistentModelID)
    }
}

private struct GridRelationSnapshotIdentity: Equatable {
    let metadata: [PhotoMetadataSnapshot]
    let memberships: [PhotoAlbumMembershipSnapshot]
}
