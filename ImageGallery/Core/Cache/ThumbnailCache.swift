//
//  ThumbnailCache.swift
//  ImageGallery
//
//  缩略图内存缓存。避免重复解码。
//  缓存策略：NSCache + 内存限制（400MB）+ 自动淘汰。
//
//  - 400MB byte cap 与 1500 countLimit 互补：byte 控制总内存，count 控制 entry 数。
//  - 维护 URL -> cached sizes 索引，invalidate(url:) 可清掉所有动态尺寸缓存。
//  - stats 与 size index 都通过 OSAllocatedUnfairLock 保护。
//

import Foundation
import AppKit
import os

nonisolated final class ThumbnailCache: @unchecked Sendable {
    struct Metrics: Sendable, Equatable {
        let hits: Int
        let misses: Int
        let evictions: Int

        var hitRate: Double {
            let total = hits + misses
            return total > 0 ? Double(hits) / Double(total) : 1.0
        }
    }

    static let shared = ThumbnailCache()

    private let cache = NSCache<NSString, NSImage>()

    // 统计计数器由 lock 保护，避免并发读写 torn snapshot。
    private struct Stats: Sendable {
        var hits: Int = 0
        var misses: Int = 0
        var evicts: Int = 0
    }
    private let statsLock = OSAllocatedUnfairLock<Stats>(initialState: Stats())

    // url → 已 set 过的 sizes 索引；invalidate(url:) 按索引清。
    // key 用 Int 不用 CGFloat，和 makeKey 端保持一致。
    private let sizeIndexLock = OSAllocatedUnfairLock<[URL: Set<Int>]>(initialState: [:])

    private let memoryPressureSource: DispatchSourceMemoryPressure?

    /// `shared` is the app-wide cache. Tests build their own instance with
    /// `observesMemoryPressure: false`: the singleton is process-global, so a
    /// parallel suite could otherwise evict entries between a `set` and the
    /// assertion that reads them back.
    init(
        totalCostLimit: Int = 400 * 1024 * 1024,
        countLimit: Int = 1500,
        observesMemoryPressure: Bool = true
    ) {
        cache.totalCostLimit = totalCostLimit
        // countLimit 防止大图库多尺寸缓存产生过多 entry。
        cache.countLimit = countLimit
        guard observesMemoryPressure else {
            memoryPressureSource = nil
            return
        }
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        memoryPressureSource = source
        source.setEventHandler { [weak self] in
            self?.handleMemoryPressure()
        }
        // The source is retained for the app lifetime and works in both the
        // normal app process and the test host without view-level observers.
        source.resume()
    }

    // MARK: - 公共方法

    /// 获取缓存的图片并记录 hit/miss 统计。
    func get(url: URL, maxPixelSize: CGFloat) -> NSImage? {
        let key = makeKey(url: url, maxPixelSize: maxPixelSize)
        if let image = cache.object(forKey: key) {
            statsLock.withLock { $0.hits += 1 }
            return image
        }
        statsLock.withLock { $0.misses += 1 }
        return nil
    }

    /// Returns the largest decoded rendition that does not exceed the target
    /// size. Cells use this only as a short-lived visual bridge while the
    /// exact rendition is decoded, so a real low-resolution photo replaces a
    /// generic placeholder during cold-cache navigation.
    func bestAvailablePreview(url: URL, targetPixelSize: CGFloat) -> NSImage? {
        let target = Int(targetPixelSize.rounded())
        let sizes = sizeIndexLock.withLock { $0[url] ?? [] }
        for size in sizes.filter({ $0 <= target }).sorted(by: >) {
            if let image = cache.object(forKey: makeKey(url: url, maxPixelSize: CGFloat(size))) {
                return image
            }
        }
        return nil
    }

    /// Reuse a rendition that meets the requested resolution, preferring the
    /// smallest sufficient one to avoid another viewer-sized decode.
    func sufficientPreview(url: URL, targetPixelSize: CGFloat) -> NSImage? {
        let target = Int(targetPixelSize.rounded(.up))
        let sizes = sizeIndexLock.withLock { $0[url] ?? [] }
        for size in sizes.filter({ $0 >= target }).sorted() {
            if let image = cache.object(forKey: makeKey(url: url, maxPixelSize: CGFloat(size))) {
                return image
            }
        }
        return nil
    }

    /// 存储图片到缓存
    /// caller 可传实际 cgImage cost；未传时 fallback 到 maxPixelSize² 估算。
    /// 同步记录 size 到索引，invalidate(url:) 按索引清。
    func set(_ image: NSImage, url: URL, maxPixelSize: CGFloat, cost: Int? = nil) {
        let key = makeKey(url: url, maxPixelSize: maxPixelSize)
        let actualCost = cost ?? Int(maxPixelSize * maxPixelSize * 4)
        cache.setObject(image, forKey: key, cost: actualCost)
        let sizeInt = Int(maxPixelSize)
        sizeIndexLock.withLock { index in
            var sizes = index[url] ?? []
            sizes.insert(sizeInt)
            index[url] = sizes
        }
    }

    /// invalidate 单张 URL 的所有缓存尺寸。
    /// 旋转 / 编辑后 thumbnail 方向变了，必须清除所有动态 size。
    func invalidate(url: URL) {
        // 从 size 索引读 url 已 cache 的 sizes，后续 remove 不需要持 sizeIndexLock。
        let sizes = sizeIndexLock.withLock { index -> Set<Int> in
            let result = index[url] ?? []
            index[url] = nil
            return result
        }
        for size in sizes {
            cache.removeObject(forKey: makeKey(url: url, maxPixelSize: CGFloat(size)))
        }
        DiskThumbnailCache.shared.invalidate(sourceURL: url)
        // 主动删的也算 evict 统计。
        statsLock.withLock { $0.evicts += sizes.count }
    }

    // MARK: - 批量工具

    /// 清空整个缓存 — 用户主动设 false (例如导入完成后, 重新载入时统一清理)
    ///   行为入口可接到用户偏好里的 reset cache 控件。
    ///   行为: NSCache.removeAll() + 清 urlSizes 索引; 不重置 stats (累计统计保留)
    func clearAll() {
        cache.removeAllObjects()
        sizeIndexLock.withLock { $0.removeAll() }
        DiskThumbnailCache.shared.clear()
    }

    /// Responds to macOS memory pressure without throwing away the reusable
    /// on-disk cache. New visible requests can still restore thumbnails from
    /// disk while speculative in-flight decodes are cancelled.
    func handleMemoryPressure() {
        cache.removeAllObjects()
        sizeIndexLock.withLock { $0.removeAll() }
        ThumbnailRequestPipeline.shared.cancelSpeculativeRequests()
        Logger.cache.notice("Thumbnail memory cache released for memory pressure")
    }

    /// 命中率 (0.0 - 1.0) — 累计 hit / (hit + miss), miss==0 时返 1.0 (避免除零)
    ///   可用于 debug menu 显示 "Thumbnail cache hit rate 87%"。
    static var hitRate: Double {
        shared.metrics.hitRate
    }

    /// Cumulative process metrics used by performance baselines and diagnostics.
    var metrics: Metrics {
        let stats = statsLock.withLock { $0 }
        return Metrics(hits: stats.hits, misses: stats.misses, evictions: stats.evicts)
    }

    // MARK: - 私有

    private func makeKey(url: URL, maxPixelSize: CGFloat) -> NSString {
        // key = "文件路径_最大像素"
        return "\(url.path)_\(Int(maxPixelSize))" as NSString
    }
}
