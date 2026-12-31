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
import os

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
        let snapshot: MainWindowRelationSnapshot
        do {
            // Share the serial reader with availability scans. Cancellation of
            // the SwiftUI task also stops a superseded read between records.
            snapshot = try await LibraryFileScan.shared.read {
                try MainWindowRelationSnapshot.read(in: container)
            }
        } catch is CancellationError {
            return
        } catch {
            // Publish neither half if a read fails.
            Logger.swiftData.error(
                "Main-window relation snapshot refresh failed; retaining prior snapshot: \(error.localizedDescription, privacy: .private)"
            )
            return
        }
        guard !Task.isCancelled, refreshToken == token else { return }
        metadata = snapshot.metadata
        memberships = snapshot.memberships
    }
}

private nonisolated struct MainWindowRelationSnapshot: Sendable {
    let metadata: [PhotoMetadataSnapshot]
    let memberships: [PhotoAlbumMembershipSnapshot]

    static func read(in container: ModelContainer) throws -> Self {
        try Task.checkCancellation()
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToRelationsStart")
        let context = ModelContext(container)
        var metadata = [PhotoMetadataSnapshot]()
        var memberships = [PhotoAlbumMembershipSnapshot]()
        try autoreleasepool {
            let descriptor = FetchDescriptor<PhotoMetadata>()
            metadata.reserveCapacity(try context.fetchCount(descriptor))
            try context.enumerate(descriptor, batchSize: 512) { record in
                try Task.checkCancellation()
                metadata.append(PhotoMetadataSnapshot(metadata: record))
            }
        }
        try autoreleasepool {
            let descriptor = FetchDescriptor<PhotoAlbumMembership>(
                sortBy: [SortDescriptor(\PhotoAlbumMembership.createdAt)]
            )
            memberships.reserveCapacity(try context.fetchCount(descriptor))
            try context.enumerate(descriptor, batchSize: 512) { record in
                try Task.checkCancellation()
                memberships.append(PhotoAlbumMembershipSnapshot(membership: record))
            }
        }
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToRelationsEnd")
        return Self(metadata: metadata, memberships: memberships)
    }
}
