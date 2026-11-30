import Foundation

/// Single source of truth for persisted library and backup compatibility.
///
/// SwiftData's current schema is V7 (V6 plus nullable web source URLs).
/// Older backup manifests remain readable because releases before this
/// contract incorrectly stamped every package as `2.0.0`, including packages
/// containing newer stores; V4 packages are accepted and migrated on restore.
nonisolated enum ImageGalleryLibraryFormat {
    static let currentSchemaVersion = "7.0.0"
    static let readableBackupSchemaVersions: Set<String> = [
        "2.0.0",
        "3.0.0",
        "4.0.0",
        "5.0.0",
        "6.0.0",
        currentSchemaVersion
    ]
}
