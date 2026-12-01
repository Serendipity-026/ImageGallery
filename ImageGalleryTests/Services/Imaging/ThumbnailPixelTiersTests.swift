//
//  ThumbnailPixelTiersTests.swift
//  ImageGalleryTests
//
//  Pixel-tier contract: the disk cache only persists grid tiers and the exact
//  viewer preview, and reads follow the same rule so a smaller rendition can
//  never be served where a larger one was requested.
//

import AppKit
import Foundation
import Testing
@testable import ImageGallery

struct ThumbnailPixelTiersTests {
    @Test func cachePolicyAcceptsGridTiersAndExactPreview() {
        #expect(ThumbnailPixelTiers.isDiskCacheable(ThumbnailPixelTiers.small))
        #expect(ThumbnailPixelTiers.isDiskCacheable(ThumbnailPixelTiers.medium))
        #expect(ThumbnailPixelTiers.isDiskCacheable(ThumbnailPixelTiers.large))
        #expect(ThumbnailPixelTiers.isDiskCacheable(720))
        #expect(ThumbnailPixelTiers.isDiskCacheable(ThumbnailPixelTiers.preview))
    }

    @Test func cachePolicyRejectsZoomRenditions() {
        // Between the high grid tier and the exact preview a rendition is
        // decoded on demand; persisting it would let a smaller file be read
        // back for a larger request.
        #expect(!ThumbnailPixelTiers.isDiskCacheable(1_280))
        #expect(!ThumbnailPixelTiers.isDiskCacheable(1_536))
        #expect(!ThumbnailPixelTiers.isDiskCacheable(1_792))
        #expect(!ThumbnailPixelTiers.isDiskCacheable(ThumbnailPixelTiers.preview + ThumbnailPixelTiers.small))
        #expect(!ThumbnailPixelTiers.isDiskCacheable(4_096))
    }

    @Test func diskCacheIgnoresNonCacheableSizes() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let source = root.appendingPathComponent("source.jpg")
        try Data("source".utf8).write(to: source)
        let cache = DiskThumbnailCache(rootDirectory: root.appendingPathComponent("cache"))
        let image = Self.makeImage()

        cache.store(image, for: source, maxPixelSize: 1_536)
        #expect(cache.image(for: source, maxPixelSize: 1_536) == nil)
        #expect(cache.metrics.writes == 0)

        cache.store(image, for: source, maxPixelSize: ThumbnailPixelTiers.preview)
        #expect(cache.image(for: source, maxPixelSize: ThumbnailPixelTiers.preview) != nil)
        #expect(cache.metrics.writes == 1)

        // A non-cacheable read is a contract rejection, not a cache miss.
        #expect(cache.image(for: source, maxPixelSize: 2_304) == nil)
        #expect(cache.metrics.misses == 0)

        // A cacheable tier with no file is a real miss.
        #expect(cache.image(for: source, maxPixelSize: ThumbnailPixelTiers.medium) == nil)
        #expect(cache.metrics.misses == 1)
    }

    private static func makeImage() -> NSImage {
        let representation = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 32,
            pixelsHigh: 24,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        if let pixels = representation.bitmapData {
            memset(pixels, 0xFF, representation.bytesPerRow * representation.pixelsHigh)
        }
        let image = NSImage(size: NSSize(width: 32, height: 24))
        image.addRepresentation(representation)
        return image
    }
}
