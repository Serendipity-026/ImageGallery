import AppKit
import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct NativePhotoFileDragWriterTests {
    @Test func writerPublishesStandardFileURLWithoutChangingSource() throws {
        let source = try makeTemporaryPhoto(named: "np502-single.jpg")
        defer { try? FileManager.default.removeItem(at: source.deletingLastPathComponent()) }

        let writer = try #require(NativePhotoFileDragWriter.make(
            fileURL: source,
            isUnavailable: false
        ))
        let pasteboard = NSPasteboard(name: .init("NP502.single.\(UUID().uuidString)"))
        pasteboard.clearContents()

        #expect(writer.writableTypes(for: pasteboard) == [.fileURL])
        #expect(pasteboard.writeObjects([writer]))
        let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]

        #expect(urls == [source.standardizedFileURL])
        #expect(FileManager.default.fileExists(atPath: source.path))
    }

    @Test func multipleWritersRoundTripInOrderAndKeepEverySource() throws {
        let first = try makeTemporaryPhoto(named: "np502-first.jpg")
        let directory = first.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: directory) }
        let second = directory.appendingPathComponent("np502-second.png")
        try Data([4, 5, 6]).write(to: second)

        let writers = try [first, second].map {
            try #require(NativePhotoFileDragWriter.make(fileURL: $0, isUnavailable: false))
        }
        let pasteboard = NSPasteboard(name: .init("NP502.multiple.\(UUID().uuidString)"))
        pasteboard.clearContents()

        #expect(pasteboard.writeObjects(writers))
        let urls = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]

        #expect(urls == [first, second].map(\.standardizedFileURL))
        #expect(FileManager.default.fileExists(atPath: first.path))
        #expect(FileManager.default.fileExists(atPath: second.path))
    }

    @Test func unavailableNonFileAndMissingSourcesCannotStartDrag() {
        #expect(NativePhotoFileDragWriter.make(
            fileURL: URL(fileURLWithPath: "/tmp/np502-missing-\(UUID().uuidString).jpg"),
            isUnavailable: false
        ) == nil)
        #expect(NativePhotoFileDragWriter.make(
            fileURL: URL(fileURLWithPath: "/tmp/np502-unavailable.jpg"),
            isUnavailable: true,
            fileExists: { _ in true }
        ) == nil)
        #expect(NativePhotoFileDragWriter.make(
            fileURL: URL(string: "https://example.com/photo.jpg")!,
            isUnavailable: false,
            fileExists: { _ in true }
        ) == nil)
    }

    private func makeTemporaryPhoto(named filename: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ImageGallery-NP502-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(filename)
        try Data([1, 2, 3]).write(to: url)
        return url
    }
}
