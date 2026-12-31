//
//  ImageLoaderTests.swift
//  ImageGalleryTests
//
//  V5.17: ThumbnailCache + ImageLoader 关键行为测试
//  镜像 MasonryMathTests pattern（无 @MainActor pure 测试）
//  避 V5.14 helper-method bug
//

import Testing
import Foundation
import AppKit
@testable import ImageGallery

struct ImageLoaderTests {
    @Test func speculativeImageDecodingSkipsOtherViewerKinds() {
        for ext in ["PDF", "md", "markdown", "docx", "mp4", "m4a", "webloc"] {
            #expect(!ImageLoader.shouldPrefetchImage(URL(fileURLWithPath: "/sample." + ext)))
        }
        for ext in ["png", "jpeg", "heic", "unknownFormat"] {
            #expect(ImageLoader.shouldPrefetchImage(URL(fileURLWithPath: "/sample." + ext)))
        }
    }

    @Test func gridOnlyWarmsPersistedDocumentCovers() {
        for ext in ["pdf", "MD", "docx"] {
            let url = URL(fileURLWithPath: "/sample." + ext)
            #expect(ImageLoader.gridPrefetchPriority(for: url, priority: .visible) == .cachedWarmup)
        }
        for ext in ["mp4", "mp3", "webloc"] {
            let url = URL(fileURLWithPath: "/sample." + ext)
            #expect(ImageLoader.gridPrefetchPriority(for: url, priority: .prefetch) == nil)
        }
        let photo = URL(fileURLWithPath: "/sample.jpg")
        #expect(ImageLoader.gridPrefetchPriority(for: photo, priority: .visible) == .visible)
    }

    @Test func sufficientPreviewUsesSmallestQualifyingRendition() {
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/preview-\(UUID()).jpg")
        let small = NSImage(size: NSSize(width: 10, height: 10))
        let medium = NSImage(size: NSSize(width: 20, height: 20))
        let large = NSImage(size: NSSize(width: 30, height: 30))
        cache.set(small, url: url, maxPixelSize: 512, cost: 100)
        cache.set(medium, url: url, maxPixelSize: 2048, cost: 100)
        cache.set(large, url: url, maxPixelSize: 4096, cost: 100)
        #expect(cache.sufficientPreview(url: url, targetPixelSize: 1024) === medium)
        #expect(cache.sufficientPreview(url: url, targetPixelSize: 3000) === large)
        #expect(cache.sufficientPreview(url: url, targetPixelSize: 4097) == nil)
    }
    // MARK: - ThumbnailCache key 行为

    @Test func thumbnailCacheKeyIncludesPixelSize() {
        // V5.17: 验证不同 maxPixelSize 生成不同 cache key
        // 600px 旧 entry 与 1200px 新 entry 共存不冲突
        // 每个 test 建自己的实例：shared 是进程级单例，并行 suite 的
        // eviction 会在 set 与断言之间把条目挤掉（已实际发生过）。
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/cache_key_\(UUID().uuidString).jpg")

        // 通过 ImageLoader 间接验 key（不能直接调 private makeKey）
        // 改用 set/get 一张临时图片，验不同 maxPixelSize 独立缓存
        let img1 = NSImage(size: NSSize(width: 10, height: 10))
        cache.set(img1, url: url, maxPixelSize: 600)
        let cached1 = cache.get(url: url, maxPixelSize: 600)
        let cached2 = cache.get(url: url, maxPixelSize: 1200)

        // 600px key 命中
        #expect(cached1 != nil, "600px cache 应命中")
        // 1200px key 不命中（独立 key）
        #expect(cached2 == nil, "1200px cache 独立——不应命中 600px entry")

        // 清缓存防污染
        cache.set(NSImage(size: .zero), url: url, maxPixelSize: 1200)
    }

    @Test func thumbnailCacheKeyIncludesURL() {
        // V5.17: 不同 URL 独立缓存；实例隔离同 thumbnailCacheKeyIncludesPixelSize
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url1 = URL(fileURLWithPath: "/tmp/cache_test_\(UUID().uuidString)_a.jpg")
        let url2 = URL(fileURLWithPath: "/tmp/cache_test_\(UUID().uuidString)_b.jpg")
        let imgA = NSImage(size: NSSize(width: 10, height: 10))
        cache.set(imgA, url: url1, maxPixelSize: 600)

        let cachedA = cache.get(url: url1, maxPixelSize: 600)
        let cachedB = cache.get(url: url2, maxPixelSize: 600)

        #expect(cachedA != nil, "url1 缓存应命中")
        #expect(cachedB == nil, "url2 独立 key——不应命中 url1 缓存")

        // 清缓存
        cache.set(NSImage(size: .zero), url: url1, maxPixelSize: 600)
    }

    // MARK: - ImageLoader 错误处理

    @Test func imageLoaderNonExistentURLReturnsNil() {
        // V5.17: 不存在 URL → 加载返回 nil（不崩溃）
        let badURL = URL(fileURLWithPath: "/tmp/nonexistent_image_\(UUID().uuidString).jpg")
        // .task 闭包需 @MainActor；用 Task + await
        let exp = Task { @MainActor in
            await ImageLoader.loadImageAsync(at: badURL, maxPixelSize: 600)
        }
        // 同步等待——Task.detached 给 .value 走 MainActor
        let result = runBlockingAsync { await exp.value }
        #expect(result == nil, "不存在 URL 应返回 nil 不崩溃")
    }

    // MARK: - ImageLoader 尺寸限制

    @Test func imageLoaderCapsLoadedImageToMaxPixelSize() async {
        // V5.17: 写入大图 + 用 maxPixelSize=200 加载 → 验证返回图 ≤ 200px
        // 写一个 800x600 PNG 临时文件
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImageLoaderTest_\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: tmp) }

        // 用 NSImage 画 800x600 红图
        let big = NSImage(size: NSSize(width: 800, height: 600))
        big.lockFocus()
        NSColor.red.set()
        NSBezierPath.fill(NSRect(origin: .zero, size: NSSize(width: 800, height: 600)))
        big.unlockFocus()

        guard let tiff = big.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            Issue.record("Failed to create PNG from NSImage")
            return
        }
        do {
            try pngData.write(to: tmp)
        } catch {
            Issue.record("Failed to write PNG: \(error)")
            return
        }

        // 加载 with maxPixelSize=200 → 应 < 200px
        let loaded = await ImageLoader.loadImageAsync(at: tmp, maxPixelSize: 200)
        #expect(loaded != nil)
        if let img = loaded {
            let maxDim = max(img.size.width, img.size.height)
            // 0.5 容差（向上取整到下个像素）
            #expect(maxDim <= 200.5, "加载图最大边 ≤ 200px (实际 \(img.size))")
        }
    }

    // MARK: - helper

    /// 同步等待 async 闭包返回（用于非 async 测试上下文）
    private func runBlockingAsync<T>(_ operation: @escaping () async -> T) -> T {
        let semaphore = DispatchSemaphore(value: 0)
        var result: T!
        Task.detached {
            result = await operation()
            semaphore.signal()
        }
        semaphore.wait()
        return result
    }
}
