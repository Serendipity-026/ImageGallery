//
//  WebImageImportRequest.swift
//  ImageGallery
//
//  Typed requests for importing images and pages supplied by the browser extension.
//

import Foundation

/// Metadata supplied by the active browser tab. No network access occurs until confirmation.
nonisolated struct WebPageImportRequest: Equatable, Sendable {
    let pageURL: URL
    let title: String
    let coverURL: URL?

    init?(pageURL: URL, title: String, coverURL: URL?) {
        guard RemoteImageHostPolicy.isAllowed(pageURL), title.utf8.count <= 512,
            coverURL.map(RemoteImageHostPolicy.isAllowed) ?? true
        else { return nil }
        self.pageURL = pageURL
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.coverURL = coverURL
    }
}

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

    /// The downloaded file's extension comes from the validated response, not
    /// the remote URL. Keep that extension even when the URL has a misleading one.
    func importedFilename(downloadedURL: URL) -> String {
        let original = (suggestedFilename as NSString).deletingPathExtension
        let invalid = CharacterSet.controlCharacters.union(CharacterSet(charactersIn: "/\\:"))
        let cleaned = String(original.unicodeScalars.map { invalid.contains($0) ? "_" : Character($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        let stem = cleaned.isEmpty ? "web-image" : String(cleaned.prefix(100))
        let ext = downloadedURL.pathExtension.lowercased()
        return ext.isEmpty ? stem : "\(stem).\(ext)"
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

    var hasMultipleSourceHosts: Bool {
        Set(requests.map { $0.sourceHost.lowercased() }).count > 1
    }
}
