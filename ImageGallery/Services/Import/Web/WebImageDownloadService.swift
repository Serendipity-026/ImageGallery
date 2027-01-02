//
//  WebImageDownloadService.swift
//  ImageGallery
//
//  Downloads web images with redirect, host, and size validation.
//

import Foundation
import UniformTypeIdentifiers

/// Blocks automatic redirect following so every hop can be re-validated by the
/// download loop. The async URLSession API may bypass this delegate on some
/// OS versions; the loop's final-URL check is the second line of defence.
nonisolated private final class RedirectGuard: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// Downloads one browser-selected public image to an app-owned temporary file.
/// HTTPS only, public hosts only, redirect hops re-validated, response type and
/// size checked. Byte-level validation remains in the existing import boundary.
nonisolated enum WebImageDownloadService {
    enum DownloadError: LocalizedError {
        case invalidResponse
        case unacceptableStatusCode(Int)
        case unexpectedContentType
        case fileTooLarge
        case unsafeRedirect
        case tooManyRedirects
        case unsafeTemporaryDirectory
        case cannotCreateDestination

        var errorDescription: String? {
            switch self {
            case .invalidResponse: "The website did not return a valid response."
            case .unacceptableStatusCode: "The image could not be downloaded from this website."
            case .unexpectedContentType: "The selected resource is not an image."
            case .fileTooLarge: "The selected image is too large to import."
            case .unsafeRedirect: "The website redirected to a blocked address."
            case .tooManyRedirects: "The website redirected too many times."
            case .unsafeTemporaryDirectory: "The download folder could not be secured."
            case .cannotCreateDestination: "The downloaded image could not be saved."
            }
        }
    }

    static let maximumFileSize = 50 * 1_024 * 1_024

    /// Never expose URLSession's full error text: it can contain a private URL.
    static func failureReason(for error: Error) -> String {
        if let downloadError = error as? DownloadError {
            switch downloadError {
            case .fileTooLarge:
                return String(localized: "webDownloadTooLarge", defaultValue: "图片超过 50 MB 的大小限制。")
            case .unexpectedContentType:
                return String(localized: "webDownloadNotImage", defaultValue: "网站返回的内容不是受支持的图片。")
            case .unsafeRedirect, .tooManyRedirects:
                return String(localized: "webDownloadRedirect", defaultValue: "图片地址跳转过多或跳转至不受支持的地址。")
            case .unsafeTemporaryDirectory, .cannotCreateDestination:
                return String(localized: "webDownloadStorage", defaultValue: "无法保存下载的临时文件。")
            case .invalidResponse, .unacceptableStatusCode:
                return String(localized: "webDownloadResponse", defaultValue: "网站未返回可用的图片，请检查链接或网站访问权限。")
            }
        }
        if (error as? URLError)?.code == .timedOut {
            return String(localized: "webDownloadTimeout", defaultValue: "下载超时，请检查网络后重试。")
        }
        return String(localized: "webDownloadFailed", defaultValue: "无法下载图片，请检查网络和图片地址。")
    }

    static func download(_ request: WebImageImportRequest) async throws -> URL {
        guard RemoteImageHostPolicy.isAllowed(request.imageURL) else {
            throw DownloadError.unsafeRedirect
        }

        let session = makeSession()
        defer { session.invalidateAndCancel() }

        var currentURL = request.imageURL
        for _ in 0...RemoteImageHostPolicy.maximumRedirects {
            let (temporaryURL, response) = try await session.download(from: currentURL)
            guard let httpResponse = response as? HTTPURLResponse else {
                removeDownloadedFile(at: temporaryURL)
                throw DownloadError.invalidResponse
            }

            // Reject any automatically followed redirect that landed on a
            // blocked host, an IP literal, http, or a non-default port.
            if let finalURL = httpResponse.url,
                !RemoteImageHostPolicy.isAllowed(finalURL)
            {
                removeDownloadedFile(at: temporaryURL)
                throw DownloadError.unsafeRedirect
            }

            if (300..<400).contains(httpResponse.statusCode) {
                guard let location = httpResponse.value(forHTTPHeaderField: "Location"),
                    let next = URL(string: location, relativeTo: currentURL)?.absoluteURL,
                    RemoteImageHostPolicy.isAllowed(next)
                else {
                    removeDownloadedFile(at: temporaryURL)
                    throw DownloadError.unsafeRedirect
                }
                removeDownloadedFile(at: temporaryURL)
                currentURL = next
                continue
            }

            guard (200..<300).contains(httpResponse.statusCode) else {
                removeDownloadedFile(at: temporaryURL)
                throw DownloadError.unacceptableStatusCode(httpResponse.statusCode)
            }

            do {
                return try finish(temporaryURL: temporaryURL, response: httpResponse)
            } catch {
                removeDownloadedFile(at: temporaryURL)
                throw error
            }
        }
        throw DownloadError.tooManyRedirects
    }

    private static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.httpMaximumConnectionsPerHost = 2
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration, delegate: RedirectGuard(), delegateQueue: nil)
    }

    static func removeTemporaryFiles(in urls: [URL]) {
        for url in urls where isTemporaryWebImportFile(url) {
            try? FileManager.default.removeItem(at: url)
            let parent = url.deletingLastPathComponent()
            if parent.deletingLastPathComponent().standardizedFileURL == temporaryDirectory().standardizedFileURL,
                UUID(uuidString: parent.lastPathComponent) != nil
            {
                try? FileManager.default.removeItem(at: parent)
            }
        }
    }

    static func isTemporaryWebImportFile(_ url: URL) -> Bool {
        url.standardizedFileURL.path.hasPrefix(temporaryDirectory().standardizedFileURL.path + "/")
    }

    // MARK: - Private

    private static func finish(temporaryURL: URL, response: HTTPURLResponse) throws -> URL {
        if response.expectedContentLength > Int64(maximumFileSize) {
            throw DownloadError.fileTooLarge
        }
        let fileSize = (try? temporaryURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        guard fileSize <= maximumFileSize else { throw DownloadError.fileTooLarge }

        // The extension comes from the response, never from the caller-supplied
        // URL, so an arbitrary payload cannot be staged under an image name.
        guard let contentType = response.value(forHTTPHeaderField: "Content-Type"),
            let fileExtension = imageFileExtension(from: contentType),
            ImageImporter.supportedImageExtensions.contains(fileExtension)
        else {
            throw DownloadError.unexpectedContentType
        }

        let directory = try prepareTemporaryDirectory()
        let destination =
            directory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(fileExtension)
        guard !FileManager.default.fileExists(atPath: destination.path) else {
            throw DownloadError.cannotCreateDestination
        }
        try FileManager.default.moveItem(at: temporaryURL, to: destination)
        return destination
    }

    private static func imageFileExtension(from header: String) -> String? {
        guard
            let mime = header.split(separator: ";").first?
                .trimmingCharacters(in: .whitespaces)
                .lowercased(),
            mime.hasPrefix("image/"),
            let type = UTType(mimeType: mime),
            let fileExtension = type.preferredFilenameExtension
        else { return nil }
        return fileExtension.lowercased()
    }

    /// Downloads live in the app's own Caches container, not the shared system
    /// temporary directory, and the directory is created with 0700.
    static func prepareTemporaryDirectory() throws -> URL {
        let fileManager = FileManager.default
        let directory = temporaryDirectory()
        if (try? fileManager.destinationOfSymbolicLink(atPath: directory.path)) != nil {
            throw DownloadError.unsafeTemporaryDirectory
        }
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory) {
            guard isDirectory.boolValue else {
                throw DownloadError.unsafeTemporaryDirectory
            }
        } else {
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: NSNumber(value: 0o700)]
            )
        }
        return directory
    }

    private static func temporaryDirectory() -> URL {
        let base =
            FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("ImageGalleryWebImports", isDirectory: true)
    }

    private static func removeDownloadedFile(at url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
}
