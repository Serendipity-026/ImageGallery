//
//  ImportViewModel+Drop.swift
//  ImageGallery
//
//  Finder drag-and-drop import entry points.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers
import os

extension ImportViewModel {
    /// Image extensions accepted on drop.
    /// Reuses the importer's whitelist so drag-and-drop stays in sync with the
    /// core import pipeline (including RAW formats).
    nonisolated static let supportedImageExtensions: Set<String> = ImageImporter.supportedImageExtensions

    /// Finder drag-and-drop import
    func handleDrop(providers: [NSItemProvider]) -> Bool {
        // OSAllocatedUnfairLock provides synchronization and Sendable conformance
        // for URL collection across provider callbacks.
        final class URLCollector: Sendable {
            nonisolated let urls = OSAllocatedUnfairLock<[URL]>(initialState: [])
        }
        let group = DispatchGroup()
        let collector = URLCollector()

        for provider in providers {
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: "public.file-url") { data, _ in
                defer { group.leave() }
                guard let data = data,
                    let url = URL(dataRepresentation: data, relativeTo: nil)
                else { return }
                let expanded = Self.expandFolders([url])
                collector.urls.withLock { $0.append(contentsOf: expanded) }
            }
        }

        group.notify(queue: .main) {
            let snapshotURLs = collector.urls.withLock { $0 }
            let imageURLs = snapshotURLs.filter {
                ImageImporter.supportedFileExtensions.contains($0.pathExtension.lowercased())
            }
            guard !imageURLs.isEmpty else {
                self.lastImportReport = ImportReport(
                    startedAt: .now,
                    entries: [
                        .init(filename: "导入", outcome: .failed, reason: Copy.Import.importNoImagesFound)
                    ])
                return
            }
            self.runImportWithDuplicateCheck(urls: imageURLs)
        }

        return true
    }

    /// Recursively expands folders. nonisolated because it only touches FileManager and no MainActor state.
    nonisolated static func expandFolders(_ urls: [URL]) -> [URL] {
        // Guard against symlink loops.
        var visited = Set<URL>()
        var result: [URL] = []
        expandFolders(urls, into: &result, visited: &visited)
        return result
    }

    nonisolated private static func expandFolders(_ urls: [URL], into result: inout [URL], visited: inout Set<URL>) {
        let fileManager = FileManager.default
        for url in urls {
            let canonical = url.standardizedFileURL.resolvingSymlinksInPath()
            if visited.contains(canonical) { continue }
            visited.insert(canonical)

            var isDir: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                if let contents = try? fileManager.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                ) {
                    expandFolders(contents, into: &result, visited: &visited)
                }
            } else {
                result.append(url)
            }
        }
    }
}
