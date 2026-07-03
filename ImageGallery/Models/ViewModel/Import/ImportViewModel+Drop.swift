//
//  ImportViewModel+Drop.swift
//  ImageGallery
//
//  V6.121.1: 抽 Finder 拖拽导入 3 业务到独立 file
//    - supportedImageExtensions: V4.49.0 静态 Set<String> 10 个图像扩展名
//    - handleDrop(providers:): V4.49.0 拖拽 NSItemProvider → 解析 fileURL → expandFolders → import
//    - expandFolders(_:) / expandFolders(_:into:visited:): V4.49.0 递归展开文件夹, V6.09 防 symlink 循环
//    跟 V6.119/120 (ContentViewModel/GridViewModel) 同范式 — 跨 file extension, 0 access control 调整
//    0 业务改动 — 全部 static func / instance func 跨 file 可见
//
//  关联字段 (主 file):
//    - runImportWithDuplicateCheck (ImportViewModel+Import.swift)
//    - main file L70-73 init
//    - handleDrop 调用 runImportWithDuplicateCheck (跟 core.runImportWithDuplicateCheck 同 module 可见)
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers
import os  // V6.285: Logger.importer

extension ImportViewModel {
    /// V4.49.0: 拖入时支持的图像扩展名
    nonisolated(unsafe) static let supportedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]

    /// Finder 拖拽导入
    func handleDrop(providers: [NSItemProvider]) -> Bool {
        // V6.285 (P0 真 bug 诊断): 拖入链入口 log — 用户拖入文件立刻看到这一行 = drop callback 真的跑了
        //   看到这一行但没 runImportWithDuplicateCheck → loadDataRepresentation callback 全部没 fire
        //   看到这一行 + 看到 runImportWithDuplicateCheck → 拖入链 OK, 走 importURLs 同链
        Logger.importer.error("V6.285 handleDrop called, providers.count=\(providers.count, privacy: .public)")
        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for provider in providers {
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: "public.file-url") { data, _ in
                defer { group.leave() }
                guard let data = data,
                      let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                let expanded = Self.expandFolders([url])
                lock.lock()
                urls.append(contentsOf: expanded)
                lock.unlock()
            }
        }

        group.notify(queue: .main) {
            let imageURLs = urls.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            guard !imageURLs.isEmpty else { return }
            self.runImportWithDuplicateCheck(urls: imageURLs)
        }

        return true
    }

    /// V4.49.0: 递归展开文件夹
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — public API (urls) + private visited 上下文 (urls:result:visited), 内部递归 + 防 symlink 循环
    static func expandFolders(_ urls: [URL]) -> [URL] {
        // V6.09: 防 symlink 循环——contentsOfDirectory + 递归无 cycle 检测
        var visited = Set<URL>()
        var result: [URL] = []
        expandFolders(urls, into: &result, visited: &visited)
        return result
    }

    private static func expandFolders(_ urls: [URL], into result: inout [URL], visited: inout Set<URL>) {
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
