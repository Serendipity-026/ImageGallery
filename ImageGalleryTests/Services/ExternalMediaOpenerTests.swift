import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct ExternalMediaOpenerTests {
    @Test func opensValidatedWebLocationAndRejectsModifiedLink() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("link.webloc")
        func write(_ value: String) throws {
            try PropertyListSerialization.data(fromPropertyList: ["URL": value], format: .xml, options: 0).write(to: file)
        }
        var opened: URL?
        let opener = ExternalMediaOpener(open: { opened = $0; return true })
        try write("https://example.com/path")
        #expect(opener.openWebLocation(at: file).failure == nil)
        #expect(opened?.absoluteString == "https://example.com/path")
        opened = nil
        try write("file:///tmp/private")
        #expect(opener.openWebLocation(at: file).failure == .invalidLink)
        #expect(opened == nil)
    }
    @Test func opensOnlyExistingLocalFiles() {
        let url = URL(fileURLWithPath: "/tmp/example.wav")
        var opened = false
        let opener = ExternalMediaOpener(exists: { _ in true }, open: { input in
            opened = input == url
            return true
        })
        if case .failure = opener.openFile(at: url) { Issue.record("Expected successful open") }
        #expect(opened)
    }

    @Test func reportsMissingFileAndFailedApplication() {
        let url = URL(fileURLWithPath: "/tmp/example.wav")
        var opened = false
        let missing = ExternalMediaOpener(exists: { _ in false }, open: { _ in opened = true; return true })
        #expect(missing.openFile(at: url).failure == .missingFile)
        #expect(!opened)
        let noApp = ExternalMediaOpener(exists: { _ in true }, open: { _ in false })
        #expect(noApp.openFile(at: url).failure == .noApplication)
    }
}

private extension Result {
    var failure: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
