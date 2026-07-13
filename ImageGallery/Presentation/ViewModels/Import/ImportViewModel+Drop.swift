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
    /// 拖入时支持的图像扩展名。
    nonisolated static let supportedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]

    /// Finder 拖拽导入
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
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                let expanded = Self.expandFolders([url])
                collector.urls.withLock { $0.append(contentsOf: expanded) }
            }
        }

        group.notify(queue: .main) {
            let snapshotURLs = collector.urls.withLock { $0 }
            let imageURLs = snapshotURLs.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            guard !imageURLs.isEmpty else {
                self.enqueueToastHandler(
                    Copy.importNoImagesFound,
                    .info,
                    .normal,
                    nil
                )
                return
            }
            self.runImportWithDuplicateCheck(urls: imageURLs)
        }

        return true
    }

    /// 递归展开文件夹。nonisolated 因为只访问 FileManager，不访问 MainActor state。
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — public API (urls) + private visited 上下文 (urls:result:visited), 内部递归 + 防 symlink 循环
    nonisolated static func expandFolders(_ urls: [URL]) -> [URL] {
        // 防 symlink 循环。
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
