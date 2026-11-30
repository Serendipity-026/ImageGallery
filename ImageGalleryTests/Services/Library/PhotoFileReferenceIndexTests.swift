import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite("Photo file reference index", .serialized)
struct PhotoFileReferenceIndexTests {
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Photo.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    @Test func canonicalPathResolvesSymlinkedDirectories() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("RefIndex_" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let real = base.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = base.appendingPathComponent("link", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try Data("x".utf8).write(to: real.appendingPathComponent("a.jpg"))

        let throughLink = PhotoFileReferenceIndex.path(for: link.appendingPathComponent("a.jpg"))
        let direct = PhotoFileReferenceIndex.path(for: real.appendingPathComponent("a.jpg"))
        #expect(throughLink == direct)
        #expect(throughLink.hasSuffix("/real/a.jpg"))
    }

    @Test func pathsIncludeOnlyFileURLs() throws {
        let container = try makeContainer()
        let context = container.mainContext
        let local = Photo(filename: "a.jpg", fileURL: URL(fileURLWithPath: "/tmp/igref/a.jpg"), fileSize: 1, width: 1, height: 1)
        let web = Photo(filename: "b.jpg", fileURL: URL(string: "https://example.com/b.jpg")!, fileSize: 0, width: 0, height: 0)
        context.insert(local)
        context.insert(web)
        try context.save()

        let paths = try PhotoFileReferenceIndex.paths(in: context)
        #expect(paths.count == 1)
        #expect(paths.contains(PhotoFileReferenceIndex.path(for: local.fileURL)))
    }

    @Test func pathsDeduplicateFilesystemAliases() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("RefIndexAlias_" + UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: base) }
        let real = base.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = base.appendingPathComponent("link", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        try Data("x".utf8).write(to: real.appendingPathComponent("a.jpg"))

        let container = try makeContainer()
        let context = container.mainContext
        let direct = Photo(filename: "a.jpg", fileURL: real.appendingPathComponent("a.jpg"), fileSize: 1, width: 1, height: 1)
        let aliased = Photo(filename: "a.jpg", fileURL: link.appendingPathComponent("a.jpg"), fileSize: 1, width: 1, height: 1)
        context.insert(direct)
        context.insert(aliased)
        try context.save()

        #expect(try PhotoFileReferenceIndex.paths(in: context).count == 1)
    }
}
