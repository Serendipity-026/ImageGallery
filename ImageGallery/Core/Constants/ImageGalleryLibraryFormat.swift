import Foundation

/// Single source of truth for persisted library and backup compatibility.
///
/// SwiftData's current schema is V8 (`ImageGallerySchemaV8`). Development builds
/// before 2026-11-30 are not compatible; the backup reader accepts only packages
/// written by the current schema. Older packages fail validation instead of being
/// partially restored.
nonisolated enum ImageGalleryLibraryFormat {
    static let currentSchemaVersion = "8.0.0"
    static let readableBackupSchemaVersions: Set<String> = [currentSchemaVersion]
}
