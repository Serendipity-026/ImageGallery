import Vision
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import ImageGallery

struct LocalVisionTests {
    @Test func signals() throws {
        let flat = try PreviewSignals(pixels: [128,128,128,128], width: 2)
        let contrast = try PreviewSignals(pixels: [0,255,255,0], width: 2)
        #expect(flat.edge == 0)
        #expect(contrast.edge == 1)
        #expect(contrast.shadows == 0.5)
        #expect(contrast.highlights == 0.5)
        #expect(throws: LocalVisionError.self) { try PreviewSignals(pixels: [], width: 0) }
    }

    @Test func analysisLifecycle() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".jpg")
        defer { try? FileManager.default.removeItem(at: url) }
        let canvas = try #require(CGContext(data: nil, width: 800, height: 400, bitsPerComponent: 8,
            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        canvas.setFillColor(gray: 1, alpha: 1)
        canvas.fillEllipse(in: CGRect(x: 0, y: 0, width: 400, height: 400))
        let image = try #require(canvas.makeImage())
        let writer = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(writer, image, [kCGImagePropertyOrientation: 6] as CFDictionary)
        #expect(CGImageDestinationFinalize(writer))
        let input = VisionInput(id: UUID(), url: url, hash: nil)
        let cache = LocalVisionCache()
        let result = try await cache.analyze(input)
        #expect(result.width == 256 && result.height == 512)
        #expect(result.score.isFinite && result.features.elementCount > 0)
        #expect(result.signals.edge > 0)
        let repeated = try await cache.analyze(input)
        #expect(result.features.uuid == repeated.features.uuid)
        await cache.clear()
        #expect(await cache.count == 0)
        _ = try await cache.analyze(input)
        try Data([0,1,2]).write(to: url)
        await #expect(throws: LocalVisionError.self) { try await cache.analyze(input) }
        #expect(await cache.count == 0)
    }

    @Test func cancelledRequestDoesNotPublish() async {
        let cache = LocalVisionCache()
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await cache.analyze(VisionInput(id: UUID(), url: URL(fileURLWithPath: "/missing"), hash: nil))
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(await cache.count == 0)
    }
}
