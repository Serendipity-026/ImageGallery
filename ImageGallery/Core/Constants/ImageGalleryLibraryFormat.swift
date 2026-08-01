import Foundation

/// Single source of truth for persisted library and backup compatibility.
///
/// SwiftData's current schema is V4. Older backup manifests remain readable
/// because releases before this contract incorrectly stamped every package as
/// `2.0.0`, including packages containing newer stores.
nonisolated enum ImageGalleryLibraryFormat {
    static let currentSchemaVersion = "4.0.0"
    static let readableBackupSchemaVersions: Set<String> = [
        "2.0.0",
        "3.0.0",
        currentSchemaVersion
    ]
}
