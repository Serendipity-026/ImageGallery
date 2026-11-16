import Foundation

/// A user-initiated request to save one public web image into the local library.
/// The browser supplies only URLs; ImageGallery owns downloading, validation,
/// deduplication, and managed-storage import.
nonisolated struct WebImageImportRequest: Equatable, Sendable {
    let imageURL: URL
    let sourcePageURL: URL?
    /// Groups images chosen in one picker session. Nil for the right-click
    /// path, which keeps its immediate single-image confirmation.
    let batchID: String?

    init?(imageURL: URL, sourcePageURL: URL? = nil, batchID: String? = nil) {
        guard Self.isSupportedRemoteURL(imageURL) else { return nil }
        guard sourcePageURL.map(Self.isSupportedRemoteURL) ?? true else { return nil }
        if let batchID = batchID {
            guard batchID.utf8.count <= 64, UUID(uuidString: batchID) != nil else { return nil }
        }
        self.imageURL = imageURL
        self.sourcePageURL = sourcePageURL
        self.batchID = batchID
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

/// One user-visible confirmation covering every image from a single picker
/// session. The coordinator flushes the group before it reaches this value.
nonisolated struct WebImageImportBatch: Equatable, Sendable {
    let requests: [WebImageImportRequest]

    var sourceHost: String {
        requests.first?.sourceHost ?? ""
    }
}
