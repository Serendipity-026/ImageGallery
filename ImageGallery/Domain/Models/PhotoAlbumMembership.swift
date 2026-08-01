import Foundation
import SwiftData

/// Non-destructive many-to-many album membership introduced by schema V4.
///
/// IDs are stored instead of mutating the released `Photo` / `Folder`
/// relationships. This preserves the V1-V3 entity checksums while allowing a
/// photo to appear in any number of albums.
@Model
final class PhotoAlbumMembership {
    @Attribute(.unique) var id: String
    var photoID: UUID
    var albumID: UUID
    var createdAt: Date

    init(photoID: UUID, albumID: UUID, createdAt: Date = Date()) {
        self.id = Self.identifier(photoID: photoID, albumID: albumID)
        self.photoID = photoID
        self.albumID = albumID
        self.createdAt = createdAt
    }

    nonisolated static func identifier(photoID: UUID, albumID: UUID) -> String {
        "\(photoID.uuidString.lowercased())|\(albumID.uuidString.lowercased())"
    }
}
