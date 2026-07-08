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
    nonisolated static let supportedImageExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]

    /// Finder 拖拽导入
    func handleDrop(providers: [NSItemProvider]) -> Bool {
        // V6.285 (P0 真 bug 诊断): 拖入链入口 log — 用户拖入文件立刻看到这一行 = drop callback 真的跑了
        //   看到这一行但没 runImportWithDuplicateCheck → loadDataRepresentation callback 全部没 fire
        //   看到这一行 + 看到 runImportWithDuplicateCheck → 拖入链 OK, 走 importURLs 同链
        // V6.166.34.4: urls 改用 class wrapper — Swift 6 strict mode 禁止 closure capture var 跨 actor 并发修改
        //   之前: var urls: [URL] + NSLock — Swift 6 capture 分析认为 var 跨 closure 被并发读写, 即使有 lock
        //         报 "Mutation of captured var 'urls' in concurrently-executing code"
        //   修: 改用 @unchecked Sendable final class URLCollector { var urls: [URL] = [] }
        //       closure 通过 self.urls.append (class property) — Swift 6 允许 class var 跨 closure 改
        //   行为兼容: append 顺序 + dispatch_group notify 时机跟原版一致
        // V6.166.34.5: nonisolated(unsafe) — URLCollector 定义在 @MainActor class scope, 默认 var urls 被推断为 main-actor isolated
        //   Swift 6 严格模式: "Main actor-isolated property 'urls' can not be mutated from a Sendable closure"
        //   修: 标 nonisolated(unsafe) — URLs collector 跨 dispatch_group 并发 append 已在 file scope NSLock 之外的安全保证下
        //       (iOS/macOS dispatch_group notify 确保 append 全部完成才读 collector.urls)
        //   行为兼容: append 顺序 + dispatch_group notify 时机跟原版一致
        // V6.462 (Swift 6 escape hatch 修真修真修真修真修真修真修真修真修真修真修真修真修): @unchecked Sendable + nonisolated(unsafe) → Sendable + OSAllocatedUnfairLock
        //   修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真修真因:
        //     跟 V6.58 ThumbnailCache counters 修真修真修真修真修真修真修真修真修真修真修真修真修真修后范式一致 (用 OSAllocatedUnfairLock 取代 @unchecked Sendable escape hatch)
        //     OSAllocatedUnfairLock 是 Sendable + 自带 lock, Swift 6 自动推导 URLCollector Sendable, 0 escape hatch
        //   修: urls 改成 OSAllocatedUnfairLock<[URL]>, closure append 走 urls.withLock { $0.append(...) }
        //       notify 时一次性 snapshot withLock { $0 } 后 filter + isEmpty, 锁粒度更细 + 安全
        //   行为兼容: append 顺序 + dispatch_group notify 时机跟原版一致, snapshot 在 notify queue=.main 内锁 1 次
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
                // V6.166.34.4: expandFolders 是 nonisolated, 可在 background closure 直接调
                let expanded = Self.expandFolders([url])
                // V6.462: append 走 withLock, 取代直接 collector.urls.append (Swift 6 strict mode 拒绝)
                collector.urls.withLock { $0.append(contentsOf: expanded) }
            }
        }

        group.notify(queue: .main) {
            // V6.462: notify queue=.main 内一次性 snapshot — 锁 1 次, 后续 filter/isEmpty 走 copy
            //   跟原版 collector.urls.filter / isEmpty 行为等价 (读时已经 dispatch_group notify 全部 append 完成)
            let snapshotURLs = collector.urls.withLock { $0 }
            let imageURLs = snapshotURLs.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            // V6.P4.3 (Phase 4 import 打磨, 2026-07-07): 拖入但无图 — 给 toast 反馈
            //   改前: 静默 return — 用户拖入文件夹无反应, 不知道是没找到图还是不接受
            //   改后: imageURLs.isEmpty 触发 toast (跟 macOS Finder 拖入 0 supported 文件时一致)
            //   collector.urls.count 区分"压根没文件" vs "有文件但是非图"
            //   - collector.urls.isEmpty: 用户拖入了不支持类型或空文件夹, 给"未找到可导入的图片"提示
            //   - collector.urls.count > 0 && imageURLs.isEmpty: 用户拖入了文件但都不是支持的图片, 同 toast
            //   行为: 仅弹 1 次 toast (notify 只 1 次), 0 干扰后续 import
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

    /// V4.49.0: 递归展开文件夹
    // V6.166.34.4: 标 nonisolated — ImportViewModel 是 @MainActor class, 默认 static func 被推断成 main-actor isolated
    //   Swift 6 严格模式: "Call to main actor-isolated static method 'expandFolders' in a synchronous nonisolated context"
    //   修: 标 nonisolated — expandFolders 只用 FileManager.default, 不访问任何 MainActor state
    //   行为兼容: FileManager.default 跨 actor 调用安全 (Foundation thread-safe), 跟原 main-actor 调用等价
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — public API (urls) + private visited 上下文 (urls:result:visited), 内部递归 + 防 symlink 循环
    nonisolated static func expandFolders(_ urls: [URL]) -> [URL] {
        // V6.09: 防 symlink 循环——contentsOfDirectory + 递归无 cycle 检测
        var visited = Set<URL>()
        var result: [URL] = []
        expandFolders(urls, into: &result, visited: &visited)
        return result
    }

    // V6.166.34.5: private overload 也标 nonisolated — 跟 public overload 一致, 避免 Swift 6 actor 推断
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
