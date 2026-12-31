//
//  ImageLoader.swift
//  ImageGallery
//
//  安全的图片加载器。
//  - 先把文件读到内存 Data（读取完立刻释放文件句柄），不锁住原文件
//  - 用 ThumbnailCache 缓存缩略图，避免重复解码
//

import Foundation
import AppKit
import ImageIO
import os

enum ImageLoader {
    /// 异步加载图片。
    /// - 缓存命中：立即返回（实际仍是同步，但通过 async 函数包装让调用方 .task 模式统一）
    /// - 缓存未命中：后台 actor 解码（不阻塞主线程）
    /// - 调用方：PhotoThumbnailView（缩略图滚动懒加载，频繁触发）
    /// - 所有未命中解码都在后台线程执行；UI 不提供同步解码开关，避免
    ///   用户偏好意外把 ImageIO 工作带回主线程。
    nonisolated static func loadImageAsync(
        at url: URL,
        maxPixelSize: CGFloat,
        priority: ThumbnailRequestPriority = .visible,
        usesDiskCache: Bool = true
    ) async -> NSImage? {
        await ThumbnailRequestPipeline.shared.image(
            for: url,
            maxPixelSize: maxPixelSize,
            priority: priority,
            usesDiskCache: usesDiskCache
        )
    }

    /// 后台线程同步加载（不经过缓存的内部版本）
    /// 使用 ImageIO URL pipeline，并启用立即缓存以优化同 URL 的多尺寸访问。
    nonisolated static func decodeAndCache(at url: URL, maxPixelSize: CGFloat) -> NSImage? {
        guard let decoded = decodeImage(at: url, maxPixelSize: maxPixelSize) else {
            return nil
        }
        ThumbnailCache.shared.set(
            decoded.image,
            url: url,
            maxPixelSize: maxPixelSize,
            cost: decoded.cost
        )
        // Disk persistence is a cache-policy decision owned by the cache:
        // grid tiers and the exact viewer preview are stored, arbitrary zoom
        // renditions are decoded on demand only.
        DiskThumbnailCache.shared.store(decoded.image, for: url, maxPixelSize: maxPixelSize)
        return decoded.image
    }

    /// Decodes a bounded ImageIO representation without choosing a cache.
    /// The caller owns cache policy, so the full-resolution viewer never puts
    /// source-sized images into the thumbnail cache.
    nonisolated static func decodeImage(
        at url: URL,
        maxPixelSize: CGFloat
    ) -> (image: NSImage, cost: Int)? {
        let firstDecode = PerformanceMetricsRecorder.shared.startupMilestone("FirstImageDecodeStart")
        defer {
            if firstDecode { PerformanceMetricsRecorder.shared.startupMilestone("FirstImageDecodeEnd") }
        }
        let signpost = PerformanceSignposts.beginThumbnailDecode()
        defer { PerformanceSignposts.endThumbnailDecode(signpost) }

        // 先区分 file-not-found 和 decode-failed，便于诊断失效引用或不支持格式。
        if !FileManager.default.fileExists(atPath: url.path) {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: 文件不存在, url=\(url.path, privacy: .private) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateWithURL decode 失败 (文件存在但 ImageIO 不接受), url=\(url.path, privacy: .private) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }

        // 立即缓存：首次访问略多解码成本，后续同 URL 多尺寸访问更快。
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateThumbnailAtIndex 失败, url=\(url.path, privacy: .private) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }

        let size = NSSize(
            width: CGFloat(cgImage.width),
            height: CGFloat(cgImage.height)
        )
        guard !Task.isCancelled else { return nil }
        let image = NSImage(cgImage: cgImage, size: size)

        // 用实际 cgImage 尺寸算 cost，避免 maxPixelSize² 估算偏大影响缓存淘汰。
        let actualCost = cgImage.bytesPerRow * cgImage.height
        guard !Task.isCancelled else { return nil }
        return (image, actualCost)
    }

    /// Builds the two ordinary grid renditions immediately after an import.
    /// The work is deliberately background-priority and bounded; importing
    /// remains responsive while later first visits can read a real image from
    /// the persistent cache instead of drawing a generic placeholder.
    nonisolated static func generateImportedThumbnailRenditions(urls: [URL]) async {
        let uniqueURLs = Array(Set(urls.map(\.standardizedFileURL)))
        for size in [ThumbnailPixelTiers.small, ThumbnailPixelTiers.medium] {
            guard !Task.isCancelled else { return }
            await prefetchThumbnails(
                urls: uniqueURLs,
                maxPixelSize: size,
                priority: .warmup,
                maximumConcurrentRequests: 2
            )
        }
    }

    /// Avoid ImageIO for files rendered by PDFKit, AVFoundation or the
    /// document reader. Keep the viewer fallback for unclassified local files.
    nonisolated static func shouldPrefetchImage(_ url: URL) -> Bool {
        url.isFileURL && LibraryMediaKind.viewerKind(for: url) == .image
    }

    // Grid documents may reuse an existing page, but a miss must never run
    // ImageIO against the original or start a speculative PDF/Markdown render.
    nonisolated static func gridPrefetchPriority(
        for url: URL, priority: ThumbnailRequestPriority
    ) -> ThumbnailRequestPriority? {
        guard url.isFileURL else { return nil }
        switch LibraryMediaKind.viewerKind(for: url) {
        case .image: return priority
        case .document: return .cachedWarmup
        case .video, .audio, .webLink: return nil
        }
    }

    /// Bounded speculative loading used by the visible-region prefetcher and
    /// startup warmup. Each request still joins the same pipeline as a visible
    /// cell, so prefetch never duplicates an active decode.
    nonisolated static func prefetchThumbnails(
        urls: [URL],
        maxPixelSize: CGFloat,
        priority: ThumbnailRequestPriority = .prefetch,
        maximumConcurrentRequests: Int,
        includeCachedDocuments: Bool = false
    ) async {
        guard !urls.isEmpty, maximumConcurrentRequests > 0 else { return }
        var iterator = urls.lazy.compactMap { url -> (URL, ThumbnailRequestPriority)? in
            if includeCachedDocuments {
                return gridPrefetchPriority(for: url, priority: priority).map { (url, $0) }
            }
            return shouldPrefetchImage(url) ? (url, priority) : nil
        }.makeIterator()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<min(maximumConcurrentRequests, urls.count) {
                guard let (url, priority) = iterator.next() else { break }
                group.addTask(priority: priority.taskPriority) {
                    _ = await Self.loadImageAsync(
                        at: url,
                        maxPixelSize: maxPixelSize,
                        priority: priority
                    )
                }
            }
            while await group.next() != nil {
                guard !Task.isCancelled, let (url, priority) = iterator.next() else { continue }
                group.addTask(priority: priority.taskPriority) {
                    _ = await Self.loadImageAsync(
                        at: url,
                        maxPixelSize: maxPixelSize,
                        priority: priority
                    )
                }
            }
        }
    }

    /// Cancels one speculative request without disturbing a visible request
    /// that may already have replaced it.
    nonisolated static func cancelThumbnailPrefetch(
        at url: URL,
        maxPixelSize: CGFloat,
        usesDiskCache: Bool = true
    ) {
        ThumbnailRequestPipeline.shared.cancelSpeculativeRequest(
            for: url,
            maxPixelSize: maxPixelSize,
            usesDiskCache: usesDiskCache
        )
    }

    /// Cancels one no-longer-visible request. Unlike prefetch cancellation,
    /// this intentionally permits cancelling a visible decode when its owner
    /// has changed selection.
    nonisolated static func cancelVisibleThumbnailRequest(
        at url: URL,
        maxPixelSize: CGFloat,
        usesDiskCache: Bool = true
    ) {
        ThumbnailRequestPipeline.shared.cancelRequest(
            for: url,
            maxPixelSize: maxPixelSize,
            usesDiskCache: usesDiskCache
        )
    }
}
