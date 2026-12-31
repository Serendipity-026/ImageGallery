import AppKit
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import ImageGallery

/// Opt-in cold-decode baselines using generated JPEG files with genuine pixel
/// dimensions. The fixtures are created once outside `measure`, so reported
/// time covers ImageIO's bounded viewer-preview decode, not fixture encoding.
nonisolated final class PhotoViewerPerformanceBaselineTests: XCTestCase {
    private static let enabledEnvironmentKey = "IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES"
    private var fixtureDirectory: URL!
    private var fixtures: [Int: URL] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment[Self.enabledEnvironmentKey] == "1",
            "Performance baselines are opt-in; set \(Self.enabledEnvironmentKey)=1 to run them."
        )

        fixtureDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImageGallery-ViewerBaseline-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
        fixtures[12] = try makeJPEG(named: "12mp", width: 4_000, height: 3_000)
        fixtures[24] = try makeJPEG(named: "24mp", width: 6_000, height: 4_000)
        fixtures[48] = try makeJPEG(named: "48mp", width: 8_000, height: 6_000)
    }

    override func tearDown() {
        if let fixtureDirectory {
            try? FileManager.default.removeItem(at: fixtureDirectory)
        }
        fixtures = [:]
        super.tearDown()
    }

    @MainActor func testPreviewDecodeAt12MPBaseline() throws { try measurePreview(megapixels: 12) }
    @MainActor func testPreviewDecodeAt24MPBaseline() throws { try measurePreview(megapixels: 24) }
    @MainActor func testPreviewDecodeAt48MPBaseline() throws { try measurePreview(megapixels: 48) }

    @MainActor private func measurePreview(megapixels: Int) throws {
        let fixture = try fixture(for: megapixels)
        measure(metrics: [XCTClockMetric(), XCTCPUMetric()], options: measurementOptions) {
            autoreleasepool {
                let decoded = ImageLoader.decodeImage(at: fixture, maxPixelSize: PhotoViewerImageRequest.maxPixelSize)
                XCTAssertNotNil(decoded)
                XCTAssertLessThanOrEqual(
                    max(decoded?.image.size.width ?? 0, decoded?.image.size.height ?? 0),
                    PhotoViewerImageRequest.maxPixelSize
                )
            }
        }
    }

    private var measurementOptions: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    private func fixture(for megapixels: Int) throws -> URL {
        try XCTUnwrap(fixtures[megapixels], "Missing \(megapixels)MP viewer fixture")
    }

    private func makeJPEG(named name: String, width: Int, height: Int) throws -> URL {
        let url = fixtureDirectory.appendingPathComponent("\(name).jpg")
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw FixtureError.contextCreationFailed
        }

        // Non-uniform content keeps the fixture closer to a camera image than
        // a single flat color while keeping its compressed on-disk size modest.
        context.setFillColor(red: 0.08, green: 0.16, blue: 0.28, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(red: 0.95, green: 0.58, blue: 0.16, alpha: 1)
        context.fill(CGRect(x: width / 8, y: height / 6, width: width * 3 / 5, height: height / 2))
        context.setFillColor(red: 0.20, green: 0.72, blue: 0.62, alpha: 1)
        context.fillEllipse(in: CGRect(x: width / 2, y: height / 4, width: width / 3, height: height / 2))

        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw FixtureError.destinationCreationFailed
        }
        CGImageDestinationAddImage(
            destination,
            image,
            [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary
        )
        guard CGImageDestinationFinalize(destination) else {
            throw FixtureError.encodeFailed
        }
        return url
    }

    private enum FixtureError: Error {
        case contextCreationFailed
        case destinationCreationFailed
        case encodeFailed
    }
}
