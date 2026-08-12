//
//  MainWindowRelationSnapshotState.swift
//  ImageGallery
//
//  Window-local, value-only relationship cache.  Root views retain Photo,
//  Folder and Tag query identities, while metadata and album links are loaded
//  into compact snapshots outside SwiftUI body evaluation.
//

import Foundation
import Observation
import SwiftData

@MainActor
@Observable
final class MainWindowRelationSnapshotState {
    private(set) var metadata: [PhotoMetadataSnapshot] = []
    private(set) var memberships: [PhotoAlbumMembershipSnapshot] = []
    private var refreshToken = UUID()

    func refresh(in modelContext: ModelContext) async {
        let token = UUID()
        refreshToken = token
        let container = modelContext.container
        let snapshot = await Task.detached(priority: .utility) { () -> MainWindowRelationSnapshot? in
            let context = ModelContext(container)
            do {
                let metadata = try context.fetch(FetchDescriptor<PhotoMetadata>())
                    .map(PhotoMetadataSnapshot.init(metadata:))
                let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>(
                    sortBy: [SortDescriptor(\PhotoAlbumMembership.createdAt)]
                ))
                .map(PhotoAlbumMembershipSnapshot.init(membership:))
                return MainWindowRelationSnapshot(metadata: metadata, memberships: memberships)
            } catch {
                return nil
            }
        }.value
        guard refreshToken == token, let snapshot else { return }
        metadata = snapshot.metadata
        memberships = snapshot.memberships
    }
}

private nonisolated struct MainWindowRelationSnapshot: Sendable {
    let metadata: [PhotoMetadataSnapshot]
    let memberships: [PhotoAlbumMembershipSnapshot]
}
