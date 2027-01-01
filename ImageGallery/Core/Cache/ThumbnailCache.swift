//
//  ThumbnailCache.swift
//  ImageGallery
//
//  Cost-bounded LRU shared by the grid and viewer. Entries and their
//  per-URL size index have the same lifetime, even after a long scroll.
//

import Darwin
import Foundation
import AppKit
import os

// Sync discipline: every mutation of `state` and its Entry links happens inside the OSAllocatedUnfairLock in this cache.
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

    // All list and dictionary mutations are confined to the same lock.
    private final class Entry {
        let url: URL
        let size: Int
        let image: NSImage
        let cost: Int
        var externalVersion: ExternalVersion?
        weak var older: Entry?
        var newer: Entry?

        init(url: URL, size: Int, image: NSImage, cost: Int) {
            self.url = url
            self.size = size
            self.image = image
            self.cost = cost
        }
    }

    // Sync discipline: only reached through ThumbnailCache.state's OSAllocatedUnfairLock; never escapes the lock.
    private struct State: @unchecked Sendable {
        var images: [URL: [Int: Entry]] = [:]
        var oldest: Entry?
        var newest: Entry?
        var cost = 0
        var count = 0
        var hits = 0
        var misses = 0
        var evicts = 0
        var lastActivity: DispatchTime = .now()
        var scheduled = false

        mutating func unlink(_ entry: Entry) {
            if oldest === entry { oldest = entry.newer }
            if newest === entry { newest = entry.older }
            entry.older?.newer = entry.newer
            entry.newer?.older = entry.older
            entry.older = nil
            entry.newer = nil
        }

        mutating func promote(_ entry: Entry) {
            guard newest !== entry else { return }
            if entry.newer != nil { unlink(entry) }
            entry.older = newest
            newest?.newer = entry
            newest = entry
            if oldest == nil { oldest = entry }
        }

        mutating func remove(_ entry: Entry) {
            unlink(entry)
            images[entry.url]?[entry.size] = nil
            if images[entry.url]?.isEmpty == true { images[entry.url] = nil }
            cost -= entry.cost
            count -= 1
        }

        mutating func clear() {
            images.removeAll()
            oldest = nil
            newest = nil
            cost = 0
            count = 0
        }
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let totalCostLimit: Int
    private let countLimit: Int
    private let idleDelay: DispatchTimeInterval
    private let idleTimer: DispatchSourceTimer?
    private let memoryPressureSource: DispatchSourceMemoryPressure?

    /// `shared` is the app-wide cache. Tests build their own instance with
    /// `observesMemoryPressure: false`: the singleton is process-global, so a
    /// parallel suite could otherwise evict entries between a `set` and the
    /// assertion that reads them back.
    init(
        totalCostLimit: Int = 96 * 1024 * 1024,
        countLimit: Int = 1500,
        observesMemoryPressure: Bool = true,
        idleDelay: DispatchTimeInterval = .seconds(4)
    ) {
        self.totalCostLimit = totalCostLimit > 0 ? totalCostLimit : Int.max
        self.countLimit = countLimit > 0 ? countLimit : Int.max
        self.idleDelay = idleDelay
        guard observesMemoryPressure else {
            idleTimer = nil
            memoryPressureSource = nil
            return
        }
        let source = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: .global(qos: .utility)
        )
        memoryPressureSource = source
        let timer = DispatchSource.makeTimerSource(queue: .global(qos: .utility))
        idleTimer = timer
        timer.setEventHandler { [weak self] in self?.trimIfIdle() }
        timer.resume()
        source.setEventHandler { [weak self] in
            self?.handleMemoryPressure()
        }
        // The source is retained for the app lifetime and works in both the
        // normal app process and the test host without view-level observers.
        source.resume()
    }

    // Use one wakeup per idle window rather than one delayed job per image.
    // Hits also extend the window, including a reversal served entirely by RAM.
    private func accessed(_ state: inout State) {
        guard let idleTimer else { return }
        state.lastActivity = .now()
        guard !state.scheduled, state.cost > totalCostLimit / 2 else { return }
        state.scheduled = true
        idleTimer.schedule(deadline: state.lastActivity + idleDelay)
    }

    private func trimIfIdle() {
        let retired: [NSImage] = state.withLock { state in
            let deadline = state.lastActivity + idleDelay
            if deadline > .now() {
                idleTimer?.schedule(deadline: deadline)
                return []
            }
            state.scheduled = false
            var removed: [NSImage] = []
            trim(&state, retired: &removed)
            return removed
        }
        // Image destruction must happen outside the lock used by visible cells.
        withExtendedLifetime(retired) {}
    }

    private func trim(_ state: inout State, retired: inout [NSImage]) {
        // Keep at least the newest rendition, even if it alone exceeds half.
        while state.count > 1, state.cost > totalCostLimit / 2, let entry = state.oldest {
            retired.append(entry.image)
            state.remove(entry)
            state.evicts += 1
        }
    }

    // General probes leave the LRU alone. The bounded directional window
    // can refresh recency so concurrent reads don't evict the next row.
    func contains(url: URL, maxPixelSize: CGFloat, refreshRecency: Bool = false) -> Bool {
        state.withLock { state in
            guard let entry = state.images[url]?[Int(maxPixelSize)] else { return false }
            if refreshRecency {
                state.promote(entry)
                accessed(&state)
            }
            return true
        }
    }

    func get(url: URL, maxPixelSize: CGFloat) -> NSImage? {
        state.withLock { state in
            guard let entry = state.images[url]?[Int(maxPixelSize)] else {
                state.misses += 1
                return nil
            }
            state.hits += 1
            state.promote(entry)
            accessed(&state)
            return entry.image
        }
    }

    func bestAvailablePreview(url: URL, targetPixelSize: CGFloat) -> NSImage? {
        let target = Int(targetPixelSize.rounded())
        return state.withLock { state in
            guard let sizes = state.images[url],
                  let size = sizes.keys.filter({ $0 <= target }).max(),
                  let entry = sizes[size] else { return nil }
            state.promote(entry)
            accessed(&state)
            return entry.image
        }
    }

    func sufficientPreview(url: URL, targetPixelSize: CGFloat) -> NSImage? {
        let target = Int(targetPixelSize.rounded(.up))
        return state.withLock { state in
            guard let sizes = state.images[url],
                  let size = sizes.keys.filter({ $0 >= target }).min(),
                  let entry = sizes[size] else { return nil }
            state.promote(entry)
            accessed(&state)
            return entry.image
        }
    }

    // Disk renditions preserve aspect ratio. A 512 x 288 bitmap should
    // not cost as much as a square one. Allow at least four bytes per
    // pixel for display, and include padding or higher precision.
    private static func bitmapCost(_ image: NSImage, maxPixelSize: CGFloat) -> Int {
        let representations = image.representations
        if representations.count == 1, let bitmap = representations.first as? NSBitmapImageRep,
           bitmap.pixelsWide > 0, bitmap.pixelsHigh > 0 {
            return max(bitmap.bytesPerRow, bitmap.pixelsWide * 4) * bitmap.pixelsHigh
        }
        return Int(maxPixelSize * maxPixelSize * 4)
    }

    func set(_ image: NSImage, url: URL, maxPixelSize: CGFloat, cost: Int? = nil) {
        let bytes = max(1, cost ?? Self.bitmapCost(image, maxPixelSize: maxPixelSize))
        PerformanceMetricsRecorder.shared.recordRendition(url: url, bytes: bytes)
        state.withLock { state in
            let entry = Entry(url: url, size: Int(maxPixelSize), image: image, cost: bytes)
            entry.externalVersion = state.images[url]?.values.first?.externalVersion
            if let old = state.images[url]?[entry.size] { state.remove(old) }
            // A single oversized rendition must not flush the working set.
            guard bytes <= totalCostLimit else { return }
            while state.count >= countLimit || state.cost > totalCostLimit - bytes {
                guard let oldest = state.oldest else { break }
                state.remove(oldest)
                state.evicts += 1
            }
            state.images[url, default: [:]][entry.size] = entry
            state.cost += bytes
            state.count += 1
            state.promote(entry)
            accessed(&state)
        }
    }

    private struct ExternalVersion: Equatable {
        let modified: Date?
        let size: Int?
    }

    /// Directory scans already have this metadata. Keep it only for live
    /// renditions. The disk cache has its own versioned keys.
    func validateExternalFile(url: URL, modified: Date?, size: Int?) {
        let version = ExternalVersion(modified: modified, size: size)
        state.withLock { state in
            guard let entries = state.images[url] else { return }
            if entries.values.contains(where: { $0.externalVersion.map { $0 != version } ?? false }) {
                for entry in entries.values { state.remove(entry) }
                state.evicts += entries.count
            } else {
                for entry in entries.values { entry.externalVersion = version }
            }
        }
    }

    func invalidate(url: URL) {
        state.withLock { state in
            guard let sizes = state.images[url] else { return }
            for entry in sizes.values { state.remove(entry) }
            state.evicts += sizes.count
        }
        DiskThumbnailCache.shared.invalidate(sourceURL: url)
    }

    func clearAll() {
        state.withLock { $0.clear() }
        DiskThumbnailCache.shared.clear()
    }

    /// Responds to macOS memory pressure without throwing away the reusable
    /// on-disk cache. New visible requests can still restore thumbnails from
    /// disk while speculative in-flight decodes are cancelled.
    func handleMemoryPressure() {
        ThumbnailRequestPipeline.shared.cancelSpeculativeRequests()
        let released = state.withLock { state in
            let bytes = state.cost
            state.clear()
            return bytes
        }
        // Only the shared cache receives OS pressure on a background queue.
        // Relinquish reusable allocator pages after dropping the last references.
        if memoryPressureSource != nil, released > 0 {
            _ = malloc_zone_pressure_relief(nil, released)
        }
        Logger.cache.notice("Thumbnail memory cache released for memory pressure")
    }

    /// 命中率 (0.0 - 1.0) — 累计 hit / (hit + miss), miss==0 时返 1.0 (避免除零)
    ///   可用于 debug menu 显示 "Thumbnail cache hit rate 87%"。
    static var hitRate: Double {
        shared.metrics.hitRate
    }

    var occupancy: (count: Int, bytes: Int) {
        state.withLock { ($0.count, $0.cost) }
    }

    var metrics: Metrics {
        state.withLock { Metrics(hits: $0.hits, misses: $0.misses, evictions: $0.evicts) }
    }
}
