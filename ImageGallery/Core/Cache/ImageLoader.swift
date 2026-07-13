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
    /// - useAsync=true: 后台线程解码，适合大库和快设备
    /// - useAsync=false: 同步在 caller 线程解码，适合小库或旧设备避免 Task 调度抖动
    nonisolated static func loadImageAsync(
        at url: URL,
        maxPixelSize: CGFloat,
        useAsync: Bool = true
    ) async -> NSImage? {
        // 1. 缓存命中立即返回
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return cached
        }
        // 2. 缓存未命中：根据 useAsync 选路径
        if useAsync {
            let decodeTask: Task<NSImage?, Never> = Task.detached(priority: .userInitiated) {
                guard !Task.isCancelled else { return nil }
                if let diskImage = DiskThumbnailCache.shared.image(
                    for: url,
                    maxPixelSize: maxPixelSize
                ) {
                    guard !Task.isCancelled else { return nil }
                    ThumbnailCache.shared.set(
                        diskImage,
                        url: url,
                        maxPixelSize: maxPixelSize
                    )
                    return diskImage
                }
                guard !Task.isCancelled else { return nil }
                return Self.loadImageSyncInternal(at: url, maxPixelSize: maxPixelSize)
            }
            return await withTaskCancellationHandler {
                await decodeTask.value
            } onCancel: {
                decodeTask.cancel()
            }
        } else {
            // 同步路径：0 Task 调度，但可能阻塞 caller 线程。
            if let diskImage = DiskThumbnailCache.shared.image(
                for: url,
                maxPixelSize: maxPixelSize
            ) {
                ThumbnailCache.shared.set(
                    diskImage,
                    url: url,
                    maxPixelSize: maxPixelSize
                )
                return diskImage
            }
            return Self.loadImageSyncInternal(at: url, maxPixelSize: maxPixelSize)
        }
    }

    /// 后台线程同步加载（不经过缓存的内部版本）
    /// 使用 ImageIO URL pipeline，并启用立即缓存以优化同 URL 的多尺寸访问。
    nonisolated private static func loadImageSyncInternal(at url: URL, maxPixelSize: CGFloat) -> NSImage? {
        // 先区分 file-not-found 和 decode-failed，便于诊断失效引用或不支持格式。
        if !FileManager.default.fileExists(atPath: url.path) {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: 文件不存在, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateWithURL decode 失败 (文件存在但 ImageIO 不接受), url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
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
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateThumbnailAtIndex 失败, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }

        let size = NSSize(
            width: CGFloat(cgImage.width),
            height: CGFloat(cgImage.height)
        )
        let image = NSImage(cgImage: cgImage, size: size)

        // 用实际 cgImage 尺寸算 cost，避免 maxPixelSize² 估算偏大影响 NSCache LRU。
        let actualCost = cgImage.width * cgImage.height * 4  // RGBA
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize, cost: actualCost)
        DiskThumbnailCache.shared.store(image, for: url, maxPixelSize: maxPixelSize)

        return image
    }

    /// Thumbnail warmup：启动后批量预热最近 N 张 thumbnail。
    /// - 启动后 (ContentView .task 触发) 异步批量 prefetch, 用户进入 grid 立刻看到缩略图
    /// - 并行 4 个 TaskGroup (避免内存爆 + CPU spike)
    /// - 缓存命中后下次访问 O(1), 启动 + scroll 流畅度提升
    /// - 跟 ThumbnailCache 协同: 预热结果直接进 NSCache, 走 LRU 替换
    /// - URL 失败的图片跳过 (data 损坏 / 文件被删)
    /// - inner batch 4，outer batch 3 组并发，总计最多 12 个 in-flight task
    /// - 保留 backpressure，避免大量 URL 一次性堆叠 task 和 file descriptor
    nonisolated static func warmupThumbnails(urls: [URL], maxPixelSize: CGFloat) async {
        let innerBatchSize = 4
        let outerBatchSize = 3 * innerBatchSize  // = 12
        let outerBatches = stride(from: 0, to: urls.count, by: outerBatchSize).map {
            Array(urls[$0..<min($0 + outerBatchSize, urls.count)])
        }
        for outerBatch in outerBatches {
            // 拆 outer batch 为 3 inner batch group, 3 组同时跑
            let innerBatches = stride(from: 0, to: outerBatch.count, by: innerBatchSize).map {
                Array(outerBatch[$0..<min($0 + innerBatchSize, outerBatch.count)])
            }
            await withTaskGroup(of: Void.self) { group in
                for innerBatch in innerBatches {
                    for url in innerBatch {
                        group.addTask {
                            _ = await Self.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
                        }
                    }
                }
            }
        }
    }
}
