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
}

nonisolated enum ImageContentValidator {
    enum ValidationError: LocalizedError, Equatable {
        case unreadableImage(URL)
        case unexpectedImageType(URL)

        var errorDescription: String? {
            switch self {
            case let .unreadableImage(url):
                return "无法读取图片内容: \(url.lastPathComponent)"
            case let .unexpectedImageType(url):
                return "图片内容与文件类型不匹配: \(url.lastPathComponent)"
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

        // Accept aliases such as .jpg/.jpeg and .tif/.tiff, but reject an
        // otherwise-decodable image whose bytes disagree with its extension.
        guard decodedType.conforms(to: declaredType) || declaredType.conforms(to: decodedType),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0,
              height > 0 else {
            throw ValidationError.unexpectedImageType(url)
        }

        return ImageFileValidation(width: width, height: height)
    }
}
