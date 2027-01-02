//
//  ImageImporter+Collect.swift
//  ImageGallery
//
//  ImageImporter file collection and async hash helpers.
//
//  Related symbols:
//    - ImageImporter (main file) — collectFiles + computeFileHashAsync are ImageImporter members
//    - supportedExtensions (stored property in the main file) — used by collectFiles
//    - SHA256 / FileHandle (CryptoKit / Foundation) — used by computeFileHashAsync
//    - importURLs — calls collectFiles
//    - dedup — calls computeFileHashAsync
//

import CryptoKit
import Foundation

extension ImageImporter {
    /// Recursively collects all image files.
    func collectFiles(at url: URL, into collection: inout [URL]) {
        // Guard against symlink cycles: track normalized paths already visited.
        var visited = Set<URL>()
        collectFiles(at: url, into: &collection, visited: &visited)
    }

    func collectFiles(at url: URL, into collection: inout [URL], visited: inout Set<URL>) {
        let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
        if visited.contains(canonical) { return }
        visited.insert(canonical)

        var isDir: ObjCBool = false
        let isDirectory = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue

        if isDirectory {
            if let enumerator = FileManager.default.enumerator(
                at: url,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) {
                for case let fileURL as URL in enumerator {
                    collectFiles(at: fileURL, into: &collection, visited: &visited)
                }
            }
        } else if supportedExtensions.contains(url.pathExtension.lowercased()) {
            collection.append(url)
        }
    }

    /// Async background hash. SHA256 reads large files on a detached task so the main thread is not blocked.
    static func computeFileHashAsync(at url: URL) async -> String? {
        await Task.detached(priority: .userInitiated) {
            Self.fileHash(at: url)
        }.value
    }

    /// Synchronous SHA256 (4 MB chunks with a reused preallocated buffer). The import
    /// pipeline and duplicate check share this implementation so the chunked read
    /// logic cannot diverge.
    nonisolated static func fileHash(at url: URL) -> String? {
        var hasher = SHA256()
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        // 4 MB chunks with a reused preallocated buffer.
        let chunkSize = 4 * 1024 * 1024
        var buffer = Data(capacity: chunkSize)
        while true {
            buffer.removeAll(keepingCapacity: true)
            guard let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty else { break }
            buffer.append(chunk)
            hasher.update(data: buffer)
        }

        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
