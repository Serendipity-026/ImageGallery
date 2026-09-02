import Foundation

/// A user-initiated request to save one public web image into the local library.
/// The browser supplies only URLs; ImageGallery owns downloading, validation,
/// deduplication, and managed-storage import.
nonisolated struct WebImageImportRequest: Equatable, Sendable {
    let imageURL: URL
    let sourcePageURL: URL?

    init?(imageURL: URL, sourcePageURL: URL? = nil) {
        guard Self.isSupportedRemoteURL(imageURL) else { return nil }
        guard sourcePageURL.map(Self.isSupportedRemoteURL) ?? true else { return nil }
        self.imageURL = imageURL
        self.sourcePageURL = sourcePageURL
    }

    var suggestedFilename: String {
        let filename = imageURL.lastPathComponent
        return filename.isEmpty ? "web-image" : filename
    }

    static func isSupportedRemoteURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              ["https"].contains(scheme),
              url.host != nil else { return false }
        return true
    }
}
