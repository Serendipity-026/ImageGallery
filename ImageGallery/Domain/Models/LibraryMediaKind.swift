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

    /// Whether the immersive viewer can present this URL. Images render in the
    /// zoom canvas and documents render as an embedded Quick Look preview inside
    /// the same viewer; media that open in their default app are excluded.
    /// Unknown extensions stay in the viewer so an unrecognised image format is
    /// never silently hidden.
    static func isRenderableInViewer(_ url: URL) -> Bool {
        guard let kind = candidate(for: url) else { return true }
        return kind == .image || kind == .document
    }

    static func candidate(for url: URL) -> Self? {
        if url.isFileURL {
            if url.pathExtension.lowercased() == "webloc" { return .webLink }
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
