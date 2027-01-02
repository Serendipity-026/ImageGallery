//
//  PhotoFileReferenceIndex.swift
//  ImageGallery
//
//  Indexes persisted photo references so orphan cleanup respects filesystem aliases.
//

import Foundation
import SwiftData

/// Persisted URL equality does not account for filesystem aliases. Before
/// deleting an alleged orphan, every persisted reference must be considered.
@MainActor
enum PhotoFileReferenceIndex {
    static func paths(in context: ModelContext) throws -> Set<String> {
        var descriptor = FetchDescriptor<Photo>()
        descriptor.propertiesToFetch = [\Photo.fileURL]
        return Set(
            try context.fetch(descriptor).compactMap { photo in
                photo.fileURL.isFileURL ? path(for: photo.fileURL) : nil
            })
    }

    nonisolated static func path(for url: URL) -> String {
        let resolved = url.resolvingSymlinksInPath()
        // A planned leaf may not exist yet. Canonicalize its existing parent
        // independently so its pin has the same spelling after creation.
        return resolved.deletingLastPathComponent().standardizedFileURL
            .appendingPathComponent(resolved.lastPathComponent).path
    }
}

/// Serialize full-library background reads so startup maintenance and file
/// monitoring don't materialize separate SwiftData scans at the same time.
/// Only value snapshots leave the actor. No staging or save runs here.
actor LibraryFileScan {
    static let shared = LibraryFileScan()

    func read<Value: Sendable>(
        _ work: @Sendable () throws -> Value
    ) rethrows -> Value {
        try autoreleasepool(invoking: work)
    }
}
