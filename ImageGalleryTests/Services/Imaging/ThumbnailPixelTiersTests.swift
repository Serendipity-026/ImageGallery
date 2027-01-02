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
    @Test func coverWritesDropOverflowAndReuseCompletedSlots() {
        let slots = DiskThumbnailCache.CoverWriteSlots()
        for _ in 0..<4 { #expect(slots.tryReserve()) }
        #expect(!slots.tryReserve())
        slots.release()
        #expect(slots.tryReserve())
        #expect(!slots.tryReserve())
        for _ in 0..<4 { slots.release() }
        for _ in 0..<4 { #expect(slots.tryReserve()) }
        #expect(!slots.tryReserve())
    }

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

    @Test func diskBitmapRoundTripPreservesPixelsAndAlpha() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = DiskThumbnailCache(rootDirectory: root)
        let source = root.appendingPathComponent("alpha.png")
        try Data("fixture".utf8).write(to: source)
        let image = Self.makeImage()
        let bitmap = try #require(image.representations.first as? NSBitmapImageRep)
        memset(try #require(bitmap.bitmapData), 0, 4)
        #expect(bitmap.colorAt(x: 0, y: 0)?.alphaComponent == 0)
        cache.store(image, for: source, maxPixelSize: ThumbnailPixelTiers.medium)
        let loaded = try #require(cache.image(for: source, maxPixelSize: ThumbnailPixelTiers.medium))
        let pixels = try #require(loaded.representations.first as? NSBitmapImageRep)
        #expect(pixels.pixelsWide == 32 && pixels.pixelsHigh == 24)
        #expect(pixels.colorAt(x: 0, y: 0)?.alphaComponent == 0)
        #expect(pixels.colorAt(x: 1, y: 1)?.alphaComponent == 1)
    }

    @Test func delayedCoverNeverWinsOverAtomicReplacement() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let cache = DiskThumbnailCache(rootDirectory: root.appendingPathComponent("cache"))
        for ext in ["mp4", "pdf", "md"] {
            let file = root.appendingPathComponent("sample." + ext)
            try Data([1]).write(to: file)
            let revision = try #require(LocalFileRevision(file))
            let tier = ThumbnailPixelTiers.medium
            cache.store(Self.makeImage(), for: file, maxPixelSize: tier, expected: revision)
            #expect(cache.image(for: file, maxPixelSize: tier) != nil)
            try Data([2]).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.modificationDate: revision.modified], ofItemAtPath: file.path)
            #expect(cache.image(for: file, maxPixelSize: tier) == nil)
            cache.store(Self.makeImage(), for: file, maxPixelSize: tier, expected: revision)
            #expect(cache.image(for: file, maxPixelSize: tier) == nil)
        }
        #expect(cache.metrics.writes == 3)
    }

    @MainActor
    @Test func diskVideoHitRestoresDurationAndRespectsTheRequestedTier() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        try FileManager.default.copyItem(at: #require(TestPaths.viewerRecording), to: file)
        defer {
            ThumbnailCache.shared.invalidate(url: file)
            try? FileManager.default.removeItem(at: file)
        }
        let tier = ThumbnailPixelTiers.medium
        let image = Self.makeImage()
        let bitmap = try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let disk = DiskThumbnailCache.shared
        disk.storeCover(bitmap, for: file, tier: tier, revision: LocalFileRevision(file))
        for _ in 0..<100 {
            if disk.image(for: file, maxPixelSize: tier) != nil { break }
            try await Task.sleep(for: .milliseconds(20))
        }
        let result = await VideoThumbnailGenerator.image(at: file, maxPixelSize: tier)
        let restored = try #require(result)
        #expect(restored.size.width == 32)
        #expect((VideoThumbnailGenerator.duration(of: restored) ?? 0) > 0)
        #expect(disk.image(for: file, maxPixelSize: ThumbnailPixelTiers.large) == nil)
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
