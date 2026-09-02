import Foundation
import UniformTypeIdentifiers

/// Downloads one browser-selected public image to an app-owned temporary file.
/// It deliberately accepts HTTPS only and leaves byte-level validation to the
/// existing import boundary before managed storage is created.
nonisolated enum WebImageDownloadService {
    enum DownloadError: LocalizedError {
        case invalidResponse
        case unacceptableStatusCode(Int)
        case unexpectedContentType
        case fileTooLarge

        var errorDescription: String? {
            switch self {
            case .invalidResponse: "The website did not return a valid response."
            case .unacceptableStatusCode: "The image could not be downloaded from this website."
            case .unexpectedContentType: "The selected resource is not an image."
            case .fileTooLarge: "The selected image is too large to import."
            }
        }
    }

    static let maximumFileSize = 50 * 1_024 * 1_024

    static func download(_ request: WebImageImportRequest) async throws -> URL {
        let (temporaryURL, response) = try await URLSession.shared.download(from: request.imageURL)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw DownloadError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw DownloadError.unacceptableStatusCode(httpResponse.statusCode)
        }
        let contentLength = httpResponse.expectedContentLength
        if contentLength > Int64(maximumFileSize) {
            throw DownloadError.fileTooLarge
        }

        let fileSize = (try? temporaryURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard fileSize <= maximumFileSize else { throw DownloadError.fileTooLarge }
        let fileExtension = preferredFileExtension(
            contentType: httpResponse.value(forHTTPHeaderField: "Content-Type"),
            sourceURL: request.imageURL
        )
        guard ImageImporter.supportedImageExtensions.contains(fileExtension) else {
            throw DownloadError.unexpectedContentType
        }

        let directory = temporaryDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(fileExtension)
        try FileManager.default.moveItem(at: temporaryURL, to: destination)
        return destination
    }

    static func removeTemporaryFiles(in urls: [URL]) {
        for url in urls where isTemporaryWebImportFile(url) {
            try? FileManager.default.removeItem(at: url)
        }
    }

    static func isTemporaryWebImportFile(_ url: URL) -> Bool {
        url.standardizedFileURL.path.hasPrefix(temporaryDirectory().standardizedFileURL.path + "/")
    }

    private static func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(
            "ImageGalleryWebImports",
            isDirectory: true
        )
    }

    private static func preferredFileExtension(contentType: String?, sourceURL: URL) -> String {
        if let contentType,
           let mimeType = contentType.split(separator: ";").first.map(String.init),
           let type = UTType(mimeType: mimeType),
           let fileExtension = type.preferredFilenameExtension {
            return fileExtension.lowercased()
        }
        return sourceURL.pathExtension.lowercased()
    }
}
