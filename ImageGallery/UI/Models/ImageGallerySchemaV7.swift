// Frozen V7 model snapshot. Do not change persistent fields.
import Foundation
import SwiftData

enum ImageGallerySchemaV7: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(7, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Photo.self as any PersistentModel.Type,
         Folder.self as any PersistentModel.Type,
         Tag.self as any PersistentModel.Type,
         SmartFolder.self as any PersistentModel.Type,
         PhotoMetadata.self as any PersistentModel.Type,
         PhotoAlbumMembership.self as any PersistentModel.Type]
    }

    // MARK: - Photo (V4 shape: no rawFileURL)

    @Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
    final class Photo {
        @Attribute(.unique) var id: UUID
        @Attribute(.spotlight) var filename: String
        var fileURL: URL
        @Attribute(.spotlight) var importedAt: Date
        var fileSize: Int64
        var width: Int
        var height: Int
        var note: String
        var folder: Folder?
        @Relationship(deleteRule: .nullify)
        var tags: [Tag] = []
        var fileHash: String?
        var sortOrder: Int = 0
        var rating: Int = 0
        var trashedAt: Date?
        var markupData: Data?
        var rawFileURL: URL?
        var colorLabel: String?
        var sourcePageURL: URL?
        var sourceImageURL: URL?

        init(
            filename: String,
            fileURL: URL,
            fileSize: Int64,
            width: Int,
            height: Int,
            importedAt: Date = .now
        ) {
            self.id = UUID()
            self.filename = filename
            self.fileURL = fileURL
            self.importedAt = importedAt
            self.fileSize = fileSize
            self.width = width
            self.height = height
            self.note = ""
            self.fileHash = nil
            self.sortOrder = 0
            self.rating = 0
        }
    }

    // MARK: - Folder

    @Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
    final class Folder {
        @Attribute(.unique) var id: UUID
        var name: String
        var createdAt: Date
        var icon: String
        var order: Int = 0

        @Relationship(deleteRule: .nullify, inverse: \Photo.folder)
        var photos: [Photo] = []

        init(name: String, icon: String = "folder.fill", order: Int = 0) {
            self.id = UUID()
            self.name = name
            self.createdAt = Date()
            self.icon = icon
            self.order = order
        }
    }

    // MARK: - Tag

    @Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
    final class Tag {
        @Attribute(.unique) var id: UUID
        var name: String
        var colorHex: String
        var createdAt: Date
        var order: Int = 0

        @Relationship(inverse: \Photo.tags)
        var photos: [Photo] = []

        init(name: String, colorHex: String = "#5B8FF9", order: Int = 0) {
            self.id = UUID()
            self.name = name
            self.colorHex = colorHex
            self.createdAt = Date()
            self.order = order
        }
    }

    // MARK: - SmartFolder

    @Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
    final class SmartFolder {
        @Attribute(.unique) var id: UUID
        var name: String
        var iconName: String
        var filterData: Data
        var order: Int
        var createdAt: Date

        init(
            id: UUID = UUID(),
            name: String,
            iconName: String = "star.fill",
            filterData: Data = Data(),
            order: Int = 0,
            createdAt: Date = .now
        ) {
            self.id = id
            self.name = name
            self.iconName = iconName
            self.filterData = filterData
            self.order = order
            self.createdAt = createdAt
        }
    }

    // MARK: - PhotoMetadata

    @Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro implicit @MainActor
    final class PhotoMetadata {
        @Attribute(.unique) var photoID: UUID
        @Attribute(.spotlight) var capturedAt: Date
        var captureDateSourceRawValue: String
        var fileCreatedAt: Date?
        var originalTimeZoneOffsetMinutes: Int?
        var originalDateTimeText: String?
        var camera: String?
        var lens: String?
        var focalLengthMM: Double?
        var apertureFNumber: Double?
        var exposureSeconds: Double?
        var iso: Int?
        var updatedAt: Date

        init(
            photoID: UUID,
            capturedAt: Date,
            captureDateSourceRawValue: String,
            updatedAt: Date = .now
        ) {
            self.photoID = photoID
            self.capturedAt = capturedAt
            self.captureDateSourceRawValue = captureDateSourceRawValue
            self.updatedAt = updatedAt
        }
    }

    // MARK: - PhotoAlbumMembership

    @Model
    final class PhotoAlbumMembership {
        @Attribute(.unique) var id: String
        var photoID: UUID
        var albumID: UUID
        var createdAt: Date

        init(photoID: UUID, albumID: UUID, createdAt: Date = .now) {
            self.id = "\(photoID.uuidString.lowercased())|\(albumID.uuidString.lowercased())"
            self.photoID = photoID
            self.albumID = albumID
            self.createdAt = createdAt
        }
    }
}
