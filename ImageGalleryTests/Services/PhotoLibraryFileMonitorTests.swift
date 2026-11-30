import Foundation
import Testing
@testable import ImageGallery

@Suite(.serialized)
struct PhotoLibraryFileMonitorTests {
    @Test func scannerMarksMissingAndReadableFiles() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("PhotoLibraryFileMonitorTests/\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let existing = root.appendingPathComponent("available.jpg")
        try Data("image".utf8).write(to: existing)
        let existingID = UUID()
        let missingID = UUID()

        let results = PhotoFileAvailabilityScanner.scan([
            (existingID, existing),
            (missingID, root.appendingPathComponent("missing.jpg"))
        ])

        #expect(results == [
            .init(photoID: existingID, state: .available),
            .init(photoID: missingID, state: .unavailable)
        ])
    }
}
