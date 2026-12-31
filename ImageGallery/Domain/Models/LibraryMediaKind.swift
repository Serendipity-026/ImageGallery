import Foundation
import UniformTypeIdentifiers

/// A candidate's broad media kind. Classification is not content validation:
/// importers must still verify the actual file or URL before persisting it.
nonisolated enum LibraryMediaKind: String, CaseIterable, Codable, Sendable {
    case image
    case video
    case audio
    case document
    case webLink

    var sidebarTitle: String {
        switch self {
        case .image: String(localized: "mediaKindImage", defaultValue: "图片")
        case .video: String(localized: "mediaKindVideo", defaultValue: "视频")
        case .audio: String(localized: "mediaKindAudio", defaultValue: "音频")
        case .document: String(localized: "mediaKindDocument", defaultValue: "文档")
        case .webLink: String(localized: "mediaKindWeb", defaultValue: "网页")
        }
    }

    /// Unknown extensions retain the image loader's existing fallback.
    /// Web links alone leave the in-app sequence.
    static func viewerKind(for url: URL) -> Self {
        candidate(for: url) ?? .image
    }

    static func isRenderableInViewer(_ url: URL) -> Bool {
        // Only web links open externally. A viewer sequence can contain
        // thousands of URLs, so skip UTType resolution for this predicate.
        if url.isFileURL { return !isWebLocationFile(url) }
        return candidate(for: url) != .webLink
    }

    private static func isWebLocationFile(_ url: URL) -> Bool {
        url.pathExtension.lowercased() == "webloc"
    }

    static func candidate(for url: URL) -> Self? {
        if url.isFileURL {
            if isWebLocationFile(url) { return .webLink }
            if ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "md", "markdown"].contains(url.pathExtension.lowercased()) { return .document }
            guard !url.pathExtension.isEmpty,
                  let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return nil }
            if type.conforms(to: .image) { return .image }
            if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
            if type.conforms(to: .audio) { return .audio }
            return nil
        }
        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              url.host != nil else { return nil }
        return .webLink
    }
}
