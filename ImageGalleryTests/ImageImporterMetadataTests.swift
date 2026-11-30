import Foundation
import CoreGraphics
import ImageIO
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct ImageImporterMetadataTests {
    @Test func webSourcesStayAssociatedWithTheirImages() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let first = root.appendingPathComponent("first.jpg")
        let second = root.appendingPathComponent("second.jpg")
        try writeJPEGWithEXIF(to: first)
        try writeJPEGWithEXIF(to: second)
        let firstRequest = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.com/first.jpg")!, sourcePageURL: URL(string: "https://example.com/first")!))
        let secondRequest = try #require(WebImageImportRequest(imageURL: URL(string: "https://example.org/second.jpg")!, sourcePageURL: URL(string: "https://example.org/second")!))
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        var importer = ImageImporter(modelContext: container.mainContext, folder: nil)
        importer.storage = PhotoStorage(rootDirectory: root.appendingPathComponent("library"))
        importer.webSources = [first: firstRequest, second: secondRequest]
        let result = await importer.importURLs([first, second])
        #expect(result.inserted == 2)
        let photos = try container.mainContext.fetch(FetchDescriptor<Photo>())
        #expect(photos.first { $0.filename == "first.jpg" }?.sourcePageURL == firstRequest.sourcePageURL)
        #expect(photos.first { $0.filename == "second.jpg" }?.sourceImageURL == secondRequest.imageURL)
    }
    @Test func importPersistsPhotoAndMetadataInTheSameSave() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np9022-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let source = root.appendingPathComponent("source.jpg")
        try writeJPEGWithEXIF(to: source)
        let expectedCreatedAt = try #require(
            try source.resourceValues(forKeys: [.creationDateKey]).creationDate
        )

        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var importer = ImageImporter(
            modelContext: container.mainContext,
            folder: nil,
            readsEXIF: false,
            preferredTimeSource: .createdAt
        )
        importer.storage = PhotoStorage(rootDirectory: root.appendingPathComponent("library"))

        let result = await importer.importURLs([source])
        #expect(result.inserted == 1)
        #expect(result.failures.isEmpty)

        let photos = try container.mainContext.fetch(FetchDescriptor<Photo>())
        let metadataRecords = try container.mainContext.fetch(FetchDescriptor<PhotoMetadata>())
        let photo = try #require(photos.first)
        let metadata = try #require(metadataRecords.first)
        #expect(metadataRecords.count == 1)
        #expect(metadata.photoID == photo.id)
        #expect(metadata.captureDateSource == .fileCreation)
        #expect(abs(metadata.capturedAt.timeIntervalSince(expectedCreatedAt)) < 0.01)
        #expect(metadata.camera == nil)
    }

    @Test func importPersistsTypedExifAndResolvedOffsetDate() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np9022-exif-import-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("source.jpg")
        try writeJPEGWithEXIF(to: source)

        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var importer = ImageImporter(
            modelContext: container.mainContext,
            folder: nil,
            readsEXIF: true,
            preferredTimeSource: .exif
        )
        importer.storage = PhotoStorage(rootDirectory: root.appendingPathComponent("library"))

        let result = await importer.importURLs([source])
        #expect(result.inserted == 1)
        let metadata = try #require(
            container.mainContext.fetch(FetchDescriptor<PhotoMetadata>()).first
        )
        #expect(metadata.captureDateSource == .exifOriginal)
        #expect(metadata.camera == "Canon EOS R5")
        #expect(metadata.lens == "RF 24-70mm")
        #expect(metadata.iso == 400)
        #expect(metadata.originalTimeZoneOffsetMinutes == 480)
        #expect(ISO8601DateFormatter().string(from: metadata.capturedAt) == "2026-07-06T16:30:00Z")
    }

    private func writeJPEGWithEXIF(to url: URL) throws {
        let width = 100
        let height = 100
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for index in stride(from: 0, to: pixels.count, by: 4) {
            pixels[index] = 255
            pixels[index + 3] = 255
        }
        let provider = try #require(CGDataProvider(data: Data(pixels) as CFData))
        let image = try #require(
            CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        )
        let destination = try #require(
            CGImageDestinationCreateWithURL(url as CFURL, "public.jpeg" as CFString, 1, nil)
        )
        let properties: [CFString: Any] = [
            kCGImagePropertyTIFFDictionary: [
                "Make" as CFString: "Canon",
                "Model" as CFString: "EOS R5"
            ] as [CFString: Any],
            kCGImagePropertyExifDictionary: [
                kCGImagePropertyExifLensModel: "RF 24-70mm",
                kCGImagePropertyExifFocalLength: 70.0,
                kCGImagePropertyExifFNumber: 2.8,
                kCGImagePropertyExifExposureTime: 0.005,
                kCGImagePropertyExifISOSpeedRatings: [400],
                kCGImagePropertyExifDateTimeOriginal: "2026:07:07 00:30:00",
                kCGImagePropertyExifOffsetTimeOriginal: "+08:00"
            ] as [CFString: Any]
        ]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        _ = try #require(CGImageDestinationFinalize(destination))
    }
}
