import AppKit
import Foundation
import Testing
@testable import ImageGallery

struct Phase2InfrastructureTests {
    @Test func pixelTierBucketsStayStable() {
        #expect(ThumbnailPixelTiers.bucket(for: 100) == 256)
        #expect(ThumbnailPixelTiers.bucket(for: 256) == 256)
        #expect(ThumbnailPixelTiers.bucket(for: 257) == 512)
        #expect(ThumbnailPixelTiers.bucket(for: 900) == 1024)
        #expect(ThumbnailPixelTiers.bucket(for: 2048) == 2048)
        #expect(ThumbnailPixelTiers.bucket(for: 2304) == 2304)
    }

    @Test func diskCacheRoundTripsAndClearsImage() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let source = root.appendingPathComponent("source.jpg")
        try Data("source".utf8).write(to: source)
        let cache = DiskThumbnailCache(rootDirectory: root.appendingPathComponent("cache"))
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

        cache.store(image, for: source, maxPixelSize: 256)
        #expect(cache.image(for: source, maxPixelSize: 256) != nil)
        #expect(cache.image(for: source, maxPixelSize: 512) == nil)
        #expect(cache.metrics.hits == 1)
        #expect(cache.metrics.misses == 1)
        #expect(cache.metrics.writes == 1)
        cache.invalidate(sourceURL: source)
        #expect(cache.image(for: source, maxPixelSize: 256) == nil)
    }

    @Test func stagedDeletionCanBeRestored() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let storage = PhotoStorage(rootDirectory: root)
        let original = storage.photosDirectory.appendingPathComponent("photo.jpg")
        try Data("photo".utf8).write(to: original)

        let staged = try storage.stageForDeletion(photoURL: original)
        #expect(!FileManager.default.fileExists(atPath: original.path))
        #expect(FileManager.default.fileExists(atPath: staged.path))

        try storage.restoreStagedDeletion(from: staged, to: original)
        #expect(FileManager.default.fileExists(atPath: original.path))
        #expect(!FileManager.default.fileExists(atPath: staged.path))
    }

    @Test func importReportCountsOutcomes() {
        let report = ImportReport(startedAt: Date(), entries: [
            .init(filename: "a.jpg", outcome: .imported),
            .init(filename: "b.raw", outcome: .skipped),
            .init(filename: "c.jpg", outcome: .failed, reason: "broken"),
            .init(filename: "d.jpg", outcome: .cancelled),
        ])

        #expect(report.importedCount == 1)
        #expect(report.skippedCount == 1)
        #expect(report.failedCount == 1)
        #expect(report.cancelledCount == 1)
    }

    @Test func zoomAnchorRemainsStable() {
        var offset = CGSize(width: 20, height: -10)
        let cursor = CGPoint(x: 120, y: 80)
        let anchorBefore = CGPoint(
            x: (cursor.x - offset.width) / 2,
            y: (cursor.y - offset.height) / 2
        )
        ZoomController.applyZoom(
            oldZoom: 2,
            newZoom: 4,
            cursorLocation: cursor,
            panOffset: &offset
        )
        let anchorAfter = CGPoint(
            x: (cursor.x - offset.width) / 4,
            y: (cursor.y - offset.height) / 4
        )
        #expect(abs(anchorBefore.x - anchorAfter.x) < 0.001)
        #expect(abs(anchorBefore.y - anchorAfter.y) < 0.001)
    }

    @Test func fitScalePreservesImageInsideViewport() {
        let scale = ZoomController.fitScale(
            intrinsicSize: CGSize(width: 4000, height: 3000),
            containerSize: CGSize(width: 1000, height: 500)
        )
        #expect(abs(scale - (1.0 / 6.0)) < 0.001)
    }
}
