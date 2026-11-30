import AppKit
import Foundation
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct ThumbnailMemoryPressureTests {
    @Test func memoryPressureReleasesOnlyMemoryCache() {
        let url = URL(fileURLWithPath: "/tmp/memory_pressure_\(UUID().uuidString).jpg")
        let cache = ThumbnailCache(observesMemoryPressure: false)
        cache.set(NSImage(size: NSSize(width: 10, height: 10)), url: url, maxPixelSize: 256)
        #expect(cache.get(url: url, maxPixelSize: 256) != nil)

        cache.handleMemoryPressure()

        #expect(cache.get(url: url, maxPixelSize: 256) == nil)
    }
}
