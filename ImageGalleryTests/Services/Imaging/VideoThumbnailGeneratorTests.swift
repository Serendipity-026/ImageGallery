import Foundation
import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct VideoThumbnailGeneratorTests {
    @Test func generatesRealVideoFrameAndRejectsMissingFile() async throws {
        let url = try #require(TestPaths.tinyVideo)
        let result = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 64)
        let cover = try #require(result)
        let duration = try #require(VideoThumbnailGenerator.duration(of: cover))
        #expect(duration > 0)
        let cached = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 64)
        #expect(cached === cover)
        #expect(result?.size.width == 32)
        let missing = URL(fileURLWithPath: "/tmp/\(UUID().uuidString).mp4")
        #expect(await VideoThumbnailGenerator.image(at: missing, maxPixelSize: 64) == nil)
    }

    @Test func previewPositionsStayWithinMedia() {
        #expect(VideoGridPreview.position(fraction: -1, duration: 15) == 0)
        #expect(VideoGridPreview.position(fraction: 0.5, duration: 15) == 7.5)
        #expect(VideoGridPreview.position(fraction: 2, duration: 0.02) < 0.02)
        #expect(VideoThumbnailGenerator.coverPositions(duration: nil) == [0, 0.1])
    }

    @Test func coverPrefersDetailOverBlackLeader() async throws {
        let context = try #require(CGContext(data: nil, width: 16, height: 16, bitsPerComponent: 8,
                                             bytesPerRow: 16, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
        context.setFillColor(gray: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        let black = try #require(context.makeImage())
        context.setFillColor(gray: 0.7, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 16))
        let detail = try #require(context.makeImage())
        #expect(await VideoThumbnailGenerator.coverScore(black) == 0)
        #expect(await VideoThumbnailGenerator.coverScore(detail) >= 32)
    }
}
