//
//  ImageContentValidator.swift
//  ImageGallery
//
//  Shared content boundary for imports and replacement originals.
//

import Foundation
import ImageIO
import UniformTypeIdentifiers

nonisolated struct ImageFileValidation: Sendable, Equatable {
    let width: Int
    let height: Int
    /// Extension implied by the decoded bytes, never by the source filename.
    /// A "fake .jpg" that is really WebP imports as .webp so the stored name,
    /// the Finder name, and the export name all agree.
    let preferredExtension: String?
}

nonisolated enum ImageContentValidator {
    enum ValidationError: LocalizedError, Equatable {
        case unreadableImage(URL)

        var errorDescription: String? {
            switch self {
            case let .unreadableImage(url):
                return "无法读取图片内容: \(url.lastPathComponent)"
            }
        }
    }

    /// Validates bytes before the caller allocates managed storage. Filename
    /// extensions remain a collection hint, never the admission decision.
    static func validate(at url: URL, supportedExtensions: Set<String>) throws -> ImageFileValidation {
        let extensionName = url.pathExtension.lowercased()
        guard supportedExtensions.contains(extensionName),
              let declaredType = UTType(filenameExtension: extensionName),
              declaredType.conforms(to: .image),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              CGImageSourceGetCount(source) > 0,
              let sourceType = CGImageSourceGetType(source),
              let decodedType = UTType(sourceType as String),
              decodedType.conforms(to: .image) else {
            throw ValidationError.unreadableImage(url)
        }

        // The filename extension is only a collection hint, never the admission
        // decision. Web downloads routinely arrive as a "fake .jpg" — WebP/PNG/
        // GIF bytes sitting under a .jpg name. Rejecting an otherwise-decodable
        // image just because its bytes disagree with the extension is
        // user-hostile and contradicts the hint-only contract above. Accept it
        // as long as ImageIO can decode it as a real image with a positive
        // pixel size.
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0,
              height > 0 else {
            throw ValidationError.unreadableImage(url)
        }

        return ImageFileValidation(
            width: width,
            height: height,
            preferredExtension: decodedType.preferredFilenameExtension
        )
    }
}
