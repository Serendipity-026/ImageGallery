import Foundation
import SwiftData

/// Persisted URL equality does not account for filesystem aliases. Before
/// deleting an alleged orphan, every persisted reference must be considered.
@MainActor
enum PhotoFileReferenceIndex {
    static func paths(in context: ModelContext) throws -> Set<String> {
        var descriptor = FetchDescriptor<Photo>()
        descriptor.propertiesToFetch = [\Photo.fileURL]
        return Set(try context.fetch(descriptor).compactMap { photo in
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
