//
//  PhotoFileIdentity.swift
//  ImageGallery
//
//  Immutable identity and revision checks for managed photo file bytes.
//

import CryptoKit
import Darwin
import Foundation
import ImageIO

/// Immutable identity of the bytes actually read, not a cached database hash.
/// Call read away from the main actor; revision checks are bounded stat calls.
nonisolated struct PhotoFileIdentity: Sendable {
    nonisolated struct Revision: Sendable, Equatable {
        let device: Int32
        let inode: UInt64
        let byteCount: Int64
        let modifiedSeconds: Int64
        let modifiedNanoseconds: Int64
        let changedSeconds: Int64
        let changedNanoseconds: Int64

        init(_ value: stat) throws {
            guard value.st_mode & S_IFMT == S_IFREG else { throw ReadError.notRegularFile }
            device = value.st_dev
            inode = value.st_ino
            byteCount = value.st_size
            modifiedSeconds = Int64(value.st_mtimespec.tv_sec)
            modifiedNanoseconds = Int64(value.st_mtimespec.tv_nsec)
            changedSeconds = Int64(value.st_ctimespec.tv_sec)
            changedNanoseconds = Int64(value.st_ctimespec.tv_nsec)
        }
    }

    enum ReadError: Error { case notRegularFile, changedDuringRead, unreadableImage }

    let url: URL
    let sha256: String
    let byteCount: Int64
    let width: Int
    let height: Int
    let exif: PhotoEXIF
    let fileCreatedAt: Date?
    let revision: Revision

    static func read(at url: URL, readsEXIF: Bool = true) throws -> Self {
        try Task.checkCancellation()
        // Opening without following a symbolic-link leaf also makes hashing
        // independent of a replacement that happens after the descriptor opens.
        let descriptor = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return Darwin.open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK)
        }
        guard descriptor >= 0 else { throw CocoaError(.fileReadUnknown) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        defer { try? handle.close() }
        var status = stat()
        guard fstat(descriptor, &status) == 0 else { throw CocoaError(.fileReadUnknown) }
        let initial = try Revision(status)
        var hash = SHA256()
        var count: Int64 = 0
        while let chunk = try handle.read(upToCount: 4 * 1024 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
            count += Int64(chunk.count)
        }
        // Video, audio, and documents keep their bytes as identity but carry no
        // pixel size or EXIF; only image bytes go through ImageIO validation.
        let mediaKind = LibraryMediaKind.candidate(for: url)
        let isImage = mediaKind == nil || mediaKind == .image
        let validation =
            isImage
            ? try ImageContentValidator.validate(
                at: url, supportedExtensions: [url.pathExtension.lowercased()]
            )
            : nil
        var exif = PhotoEXIF()
        if readsEXIF && isImage {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            else {
                throw ReadError.unreadableImage
            }
            // Parse the bytes just checked, not the URL-only Inspector cache.
            exif = PhotoEXIFReader.parse(properties)
        }
        let createdAt = try url.resourceValues(forKeys: [.creationDateKey]).creationDate
        guard fstat(descriptor, &status) == 0,
            try Revision(status) == initial,
            count == initial.byteCount,
            try currentRevision(at: url) == initial
        else {
            throw ReadError.changedDuringRead
        }
        return Self(
            url: url, sha256: hash.finalize().map { String(format: "%02x", $0) }.joined(),
            byteCount: count, width: validation?.width ?? 0, height: validation?.height ?? 0,
            exif: exif, fileCreatedAt: createdAt, revision: initial
        )
    }

    func isCurrent(at candidate: URL) -> Bool {
        candidate.standardizedFileURL.path == url.standardizedFileURL.path
            && (try? Self.currentRevision(at: candidate)) == revision
    }

    private static func currentRevision(at url: URL) throws -> Revision {
        var status = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return lstat(path, &status)
        }
        guard result == 0 else { throw CocoaError(.fileReadUnknown) }
        return try Revision(status)
    }
}
