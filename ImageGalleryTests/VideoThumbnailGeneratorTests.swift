import Foundation
import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct VideoThumbnailGeneratorTests {
    @Test func generatesRealVideoFrameAndRejectsMissingFile() async {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/tiny-video.mp4")
        let result = await VideoThumbnailGenerator.image(at: url, maxPixelSize: 64)
        #expect(result != nil)
        #expect(result?.size.width == 32)
        let missing = URL(fileURLWithPath: "/tmp/\(UUID().uuidString).mp4")
        #expect(await VideoThumbnailGenerator.image(at: missing, maxPixelSize: 64) == nil)
    }
}
