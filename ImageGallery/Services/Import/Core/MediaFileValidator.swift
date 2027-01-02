//
//  MediaFileValidator.swift
//  ImageGallery
//
//  Validates audio/video content before a managed copy is created.
//

import AVFoundation
import Foundation
import PDFKit

/// Inspects audio/video contents before a managed copy can be created.
/// Extensions select the expected kind; AVFoundation verifies the media track.
nonisolated enum MediaFileValidator {
    struct Result: Sendable, Equatable {
        let kind: LibraryMediaKind
        /// Some containers have no finite duration; the file is still usable.
        let durationSeconds: Double?
    }

    enum ValidationError: LocalizedError, Equatable {
        case unsupportedFile
        case unreadableMedia
        case missingExpectedTrack

        var errorDescription: String? {
            switch self {
            case .unsupportedFile: return "不支持此媒体文件类型。"
            case .unreadableMedia: return "无法读取媒体文件。"
            case .missingExpectedTrack: return "文件内容与媒体类型不匹配。"
            }
        }
    }

    /// Inspect the ZIP central directory only; never expand untrusted contents.
    private static func hasOfficePackageStructure(_ handle: FileHandle, extension ext: String) throws -> Bool {
        let length = try handle.seekToEnd()
        let tailLength = min(length, 65_557)
        try handle.seek(toOffset: length - tailLength)
        let tail = [UInt8](try handle.readToEnd() ?? Data())
        guard tail.count >= 22 else { return false }
        func u16(_ b: [UInt8], _ i: Int) -> Int { Int(b[i]) | Int(b[i + 1]) << 8 }
        func u32(_ b: [UInt8], _ i: Int) -> Int { u16(b, i) | u16(b, i + 2) << 16 }
        let signature: [UInt8] = [0x50, 0x4b, 0x05, 0x06]
        guard
            let eocd = stride(from: tail.count - 22, through: 0, by: -1).first(where: {
                Array(tail[$0..<$0 + 4]) == signature && $0 + 22 + u16(tail, $0 + 20) == tail.count
            })
        else { return false }
        let size = u32(tail, eocd + 12)
        let offset = u32(tail, eocd + 16)
        guard size > 0, size <= 8_388_608, UInt64(offset) + UInt64(size) <= length else { return false }
        try handle.seek(toOffset: UInt64(offset))
        let directory = [UInt8](try handle.read(upToCount: size) ?? Data())
        guard directory.count == size else { return false }
        var names = Set<String>()
        var cursor = 0
        while cursor + 46 <= directory.count {
            guard Array(directory[cursor..<cursor + 4]) == [0x50, 0x4b, 0x01, 0x02] else { return false }
            let nameLength = u16(directory, cursor + 28)
            let extraLength = u16(directory, cursor + 30)
            let commentLength = u16(directory, cursor + 32)
            let end = cursor + 46 + nameLength + extraLength + commentLength
            guard end <= directory.count,
                let name = String(bytes: directory[(cursor + 46)..<(cursor + 46 + nameLength)], encoding: .utf8)
            else { return false }
            names.insert(name)
            cursor = end
        }
        guard cursor == directory.count else { return false }
        let required =
            ext == "docx" ? "word/document.xml" : (ext == "xlsx" ? "xl/workbook.xml" : "ppt/presentation.xml")
        return names.contains("[Content_Types].xml") && names.contains(required)
    }

    static func webLinkURL(at url: URL) throws -> URL {
        guard url.isFileURL, url.pathExtension.lowercased() == "webloc" else { throw ValidationError.unsupportedFile }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: 65_537) ?? Data()
        guard data.count <= 65_536,
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil),
            let dictionary = plist as? [String: Any],
            let raw = dictionary["URL"] as? String,
            raw.utf8.count <= 8_192,
            let components = URLComponents(string: raw),
            let scheme = components.scheme?.lowercased(), ["http", "https"].contains(scheme),
            let host = components.host, !host.isEmpty,
            components.user == nil, components.password == nil,
            let destination = components.url
        else {
            throw ValidationError.unreadableMedia
        }
        return destination
    }

    static func webLinkCoverData(at url: URL) -> Data? {
        guard url.isFileURL, url.pathExtension.lowercased() == "webloc",
            let handle = try? FileHandle(forReadingFrom: url)
        else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 65_537), data.count <= 65_536,
            let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
            let cover = plist["ImageGalleryCover"] as? Data, cover.count <= 48_000
        else { return nil }
        return cover
    }

    static func validate(at url: URL) async throws -> Result {
        guard url.isFileURL, let kind = LibraryMediaKind.candidate(for: url) else {
            throw ValidationError.unsupportedFile
        }
        if kind == .webLink {
            _ = try webLinkURL(at: url)
            return Result(kind: kind, durationSeconds: nil)
        }
        if kind == .document {
            return try validateDocument(at: url)
        }
        guard kind == .video || kind == .audio else { throw ValidationError.unsupportedFile }
        return try await validateAVMedia(at: url, kind: kind)
    }

    private static func validateDocument(at url: URL) throws -> Result {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let prefix = try handle.read(upToCount: 8) ?? Data()
        let ext = url.pathExtension.lowercased()
        let valid: Bool
        switch ext {
        case "pdf": valid = PDFDocument(url: url) != nil
        case "docx", "xlsx", "pptx": valid = try hasOfficePackageStructure(handle, extension: ext)
        case "doc", "xls", "ppt": valid = prefix.starts(with: [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1])
        case "md", "markdown":
            try handle.seek(toOffset: 0)
            let contents = try handle.readToEnd() ?? Data()
            valid = String(data: contents, encoding: .utf8) != nil
        default: valid = false
        }
        guard valid else { throw ValidationError.unreadableMedia }
        return Result(kind: .document, durationSeconds: nil)
    }

    private static func validateAVMedia(at url: URL, kind: LibraryMediaKind) async throws -> Result {
        let asset = AVURLAsset(url: url)
        do {
            let mediaType: AVMediaType = kind == .video ? .video : .audio
            let tracks = try await asset.loadTracks(withMediaType: mediaType)
            guard !tracks.isEmpty else { throw ValidationError.missingExpectedTrack }
            let duration = try await asset.load(.duration).seconds
            let seconds = duration.isFinite && duration >= 0 ? duration : nil
            return Result(kind: kind, durationSeconds: seconds)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as ValidationError {
            throw error
        } catch {
            throw ValidationError.unreadableMedia
        }
    }
}
