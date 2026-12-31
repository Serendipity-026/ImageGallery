import AppKit
import Foundation
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct ThumbnailMemoryPressureTests {
    @Test func prefetchProbeDoesNotEvictRecentlyViewedPhoto() {
        let cache = ThumbnailCache(totalCostLimit: 30, countLimit: 2, observesMemoryPressure: false)
        let urls = (0..<3).map { URL(fileURLWithPath: "/tmp/lru-\($0).jpg") }
        let image = NSImage(size: NSSize(width: 10, height: 10))
        for url in urls.prefix(2) { cache.set(image, url: url, maxPixelSize: 256, cost: 10) }
        #expect(cache.get(url: urls[0], maxPixelSize: 256) === image)
        #expect(cache.contains(url: urls[1], maxPixelSize: 256))
        cache.set(image, url: urls[2], maxPixelSize: 256, cost: 10)
        #expect(cache.get(url: urls[0], maxPixelSize: 256) === image)
        #expect(cache.bestAvailablePreview(url: urls[1], targetPixelSize: 512) == nil)
        // A predicted row gets one more turn before the newly inserted row.
        #expect(cache.contains(url: urls[2], maxPixelSize: 256, refreshRecency: true))
        cache.set(image, url: urls[1], maxPixelSize: 256, cost: 10)
        #expect(!cache.contains(url: urls[0], maxPixelSize: 256))
        #expect(cache.contains(url: urls[2], maxPixelSize: 256))
        #expect(cache.metrics.evictions == 2)
    }

    @Test func rectangularBitmapsUsePaddedRowCost() throws {
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 16, pixelsHigh: 8, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 80, bitsPerPixel: 32
        ))
        let image = NSImage(size: NSSize(width: 16, height: 8))
        image.addRepresentation(bitmap)
        let cache = ThumbnailCache(totalCostLimit: 1280, observesMemoryPressure: false)
        let urls = (0..<3).map { URL(fileURLWithPath: "/tmp/bitmap-\($0).png") }
        for url in urls.prefix(2) { cache.set(image, url: url, maxPixelSize: 16) }
        #expect(cache.contains(url: urls[0], maxPixelSize: 16))
        cache.set(image, url: urls[2], maxPixelSize: 16, cost: 1)
        #expect(!cache.contains(url: urls[0], maxPixelSize: 16))
        #expect(cache.contains(url: urls[1], maxPixelSize: 16))
    }

    @Test func replacementAndOversizedPreviewRespectByteLimit() {
        let cache = ThumbnailCache(totalCostLimit: 20, observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/cost-test.jpg")
        let image = NSImage(size: NSSize(width: 10, height: 10))
        cache.set(image, url: url, maxPixelSize: 256, cost: 15)
        cache.set(image, url: url, maxPixelSize: 256, cost: 10)
        cache.set(image, url: url, maxPixelSize: 512, cost: 10)
        cache.set(image, url: url, maxPixelSize: 2048, cost: 25)
        #expect(cache.sufficientPreview(url: url, targetPixelSize: 2048) == nil)
        #expect(cache.bestAvailablePreview(url: url, targetPixelSize: 256) === image)
        #expect(cache.metrics.evictions == 0)
        cache.set(image, url: url, maxPixelSize: 640, cost: 10)
        #expect(cache.get(url: url, maxPixelSize: 512) == nil)
        #expect(cache.get(url: url, maxPixelSize: 256) === image)
        cache.set(image, url: url, maxPixelSize: 1024, cost: 20)
        #expect(cache.metrics.evictions == 3)
        #expect(cache.bestAvailablePreview(url: url, targetPixelSize: 640) == nil)
    }

    @Test func idleCacheReleasesOlderImagesButKeepsRecentlyViewedRenditions() async throws {
        let cache = ThumbnailCache(totalCostLimit: 40, idleDelay: .milliseconds(100))
        let urls = (0..<4).map { URL(fileURLWithPath: "/tmp/idle-\($0).jpg") }
        let image = NSImage(size: NSSize(width: 1, height: 1))
        for url in urls { cache.set(image, url: url, maxPixelSize: 256, cost: 10) }
        #expect(cache.get(url: urls[0], maxPixelSize: 256) === image)
        for _ in 0..<100 where cache.occupancy.bytes > 20 {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(cache.occupancy.bytes == 20)
        #expect(cache.occupancy.count == 2)
        #expect(cache.contains(url: urls[0], maxPixelSize: 256))
        #expect(cache.contains(url: urls[3], maxPixelSize: 256))
        #expect(cache.bestAvailablePreview(url: urls[1], targetPixelSize: 512) == nil)
        #expect(cache.metrics.evictions == 2)
        cache.set(image, url: urls[2], maxPixelSize: 2048, cost: 35)
        try await Task.sleep(for: .milliseconds(250))
        #expect(cache.occupancy.bytes == 35)
        #expect(cache.contains(url: urls[2], maxPixelSize: 2048))
    }

    @Test func pressureDropsLastCacheReferenceAndAllowsRefill() {
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/cache-release.jpg")
        weak var released: NSImage?
        autoreleasepool {
            let image = NSImage(size: NSSize(width: 4, height: 4))
            released = image
            cache.set(image, url: url, maxPixelSize: 256, cost: 64)
            cache.set(image, url: url, maxPixelSize: 512, cost: 64)
        }
        #expect(released != nil)
        cache.handleMemoryPressure()
        #expect(released == nil)
        #expect(cache.occupancy.count == 0)
        #expect(cache.occupancy.bytes == 0)
        let replacement = NSImage(size: NSSize(width: 4, height: 4))
        cache.set(replacement, url: url, maxPixelSize: 256, cost: 64)
        #expect(cache.get(url: url, maxPixelSize: 256) === replacement)
    }

    @Test func memoryPressureReleasesOnlyMemoryCache() {
        let url = URL(fileURLWithPath: "/tmp/memory_pressure_\(UUID().uuidString).jpg")
        let cache = ThumbnailCache(observesMemoryPressure: false)
        cache.set(NSImage(size: NSSize(width: 10, height: 10)), url: url, maxPixelSize: 256)
        #expect(cache.get(url: url, maxPixelSize: 256) != nil)

        cache.handleMemoryPressure()

        #expect(cache.get(url: url, maxPixelSize: 256) == nil)
    }
}
