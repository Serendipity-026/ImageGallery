import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct MediaImportTests {
    @Test func importsWebLocationAndRejectsUnsafeLink() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("网页标题.webloc")
        let bad = root.appendingPathComponent("unsafe.webloc")
        let cover = Data([1, 2, 3])
        try PropertyListSerialization.data(fromPropertyList: ["URL": "https://example.com/article", "ImageGalleryCover": cover], format: .xml, options: 0).write(to: source)
        try PropertyListSerialization.data(fromPropertyList: ["URL": "file:///tmp/private"], format: .xml, options: 0).write(to: bad)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let importer = ImageImporter(modelContext: container.mainContext, folder: nil, storage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")))
        let result = await importer.importURLs([source, bad])
        #expect(result.inserted == 1)
        #expect(result.failures.count == 1)
        let item = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(item.filename == "网页标题.webloc")
        #expect(item.fileURL != source)
        #expect(LibraryMediaKind.candidate(for: item.fileURL) == .webLink)
        #expect(try MediaFileValidator.webLinkURL(at: item.fileURL).absoluteString == "https://example.com/article")
        #expect(MediaFileValidator.webLinkCoverData(at: item.fileURL) == cover)
    }
    @Test func importsAudioAndRejectsInvalidFile() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let audio = root.appendingPathComponent("sound.wav")
        var wave = Data([0x52,0x49,0x46,0x46,0x64,0x06,0x00,0x00,0x57,0x41,0x56,0x45,
                         0x66,0x6d,0x74,0x20,0x10,0x00,0x00,0x00,0x01,0x00,0x01,0x00,
                         0x40,0x1f,0x00,0x00,0x80,0x3e,0x00,0x00,0x02,0x00,0x10,0x00,
                         0x64,0x61,0x74,0x61,0x40,0x06,0x00,0x00])
        wave.append(Data(repeating: 0, count: 1600))
        try wave.write(to: audio)
        let fake = root.appendingPathComponent("fake.mp3")
        try Data("invalid".utf8).write(to: fake)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let storage = PhotoStorage(rootDirectory: root.appendingPathComponent("library"))
        let importer = ImageImporter(modelContext: container.mainContext, folder: nil, storage: storage)
        let result = await importer.importURLs([audio, fake])
        #expect(result.inserted == 1)
        #expect(result.failures.count == 1)
        let item = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(item.filename == "sound.wav")
        #expect(LibraryMediaKind.candidate(for: item.fileURL) == .audio)
        #expect(item.fileURL != audio)
        #expect(try Data(contentsOf: item.fileURL) == wave)
        #expect(item.width == 0 && item.height == 0)
    }
    @Test func importsMarkdownIntoManagedLibrary() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("note.md")
        let contents = Data("# 测试文档".utf8)
        try contents.write(to: source)
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let importer = ImageImporter(modelContext: container.mainContext, folder: nil, storage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")))
        let result = await importer.importURLs([source])
        #expect(result.inserted == 1)
        let item = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(LibraryMediaKind.candidate(for: item.fileURL) == .document)
        #expect(try Data(contentsOf: item.fileURL) == contents)
    }

    @Test func importsRealVideoIntoManagedLibrary() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let source = TestPaths.fixtures.appendingPathComponent("tiny-video.mp4")
        let container = try ModelContainer(for: Schema(versionedSchema: ImageGalleryCurrentSchema.self), configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let importer = ImageImporter(modelContext: container.mainContext, folder: nil,
            storage: PhotoStorage(rootDirectory: root.appendingPathComponent("library")))
        let result = await importer.importURLs([source])
        #expect(result.inserted == 1)
        #expect(result.failures.isEmpty)
        let item = try #require(try container.mainContext.fetch(FetchDescriptor<Photo>()).first)
        #expect(LibraryMediaKind.candidate(for: item.fileURL) == .video)
        #expect(try Data(contentsOf: item.fileURL) == Data(contentsOf: source))
    }

}
