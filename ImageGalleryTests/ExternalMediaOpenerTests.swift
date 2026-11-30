import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct ExternalMediaOpenerTests {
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
