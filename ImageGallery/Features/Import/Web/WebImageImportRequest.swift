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
        guard !filename.isEmpty, filename.count <= 255 else { return "web-image" }
        return filename
    }

    /// Delegates to the shared host policy so request construction and the
    /// download layer apply exactly the same allow rules.
    static func isSupportedRemoteURL(_ url: URL) -> Bool {
        RemoteImageHostPolicy.isAllowed(url)
    }

    /// Host shown in the import confirmation prompt.
    var sourceHost: String {
        sourcePageURL?.host ?? imageURL.host ?? ""
    }
}
