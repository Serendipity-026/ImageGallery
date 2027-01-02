import Foundation
import SwiftData
import Testing
import os

@testable import ImageGallery

@Suite(.serialized)
struct PhotoLibraryFileMonitorTests {
    @Test func replacingWatchCancelsPendingEventsAndStopIsIdempotent() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = root.appendingPathComponent("first")
        let second = root.appendingPathComponent("second")
        try fm.createDirectory(at: first, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try fm.createDirectory(at: second, withIntermediateDirectories: true)
        let monitor = PhotoLibraryFileMonitor()
        let events = OSAllocatedUnfairLock(initialState: [String]())
        try monitor.start(directory: first) { events.withLock { $0.append("old") } }
        try Data([1]).write(to: first.appendingPathComponent("pending"))
        try await Task.sleep(for: .milliseconds(60))
        try monitor.start(directory: second) { events.withLock { $0.append("current") } }
        try Data([2]).write(to: first.appendingPathComponent("ignored"))
        try Data([3]).write(to: second.appendingPathComponent("visible"))
        for _ in 0..<60 {
            if events.withLock({ $0.contains("current") }) { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        monitor.stop()
        monitor.stop()
        try Data([4]).write(to: second.appendingPathComponent("after-stop"))
        try await Task.sleep(for: .milliseconds(450))
        #expect(events.withLock { $0 } == ["current"])
    }

    @MainActor
    @Test func scanAcrossBatchesKeepsOnlyChangedURLs() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let existing = root.appendingPathComponent("available.jpg")
        let missing = root.appendingPathComponent("missing.jpg")
        try Data("image".utf8).write(to: existing)
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        var ids = [UUID]()
        for index in 0...514 {
            let photo = Photo(
                filename: "\(index).jpg", fileURL: index == 0 || index == 514 ? missing : existing,
                fileSize: 5, width: 1, height: 1)
            container.mainContext.insert(photo)
            ids.append(photo.id)
        }
        try container.mainContext.save()
        let previous: Set<UUID> = [ids[0], ids[1]]
        let snapshot = try await LibraryFileScan.shared.read {
            try ExternalFileAvailabilitySnapshot.scan(container: container, previous: previous)
        }
        #expect(snapshot.unavailable == Set([ids[0], ids[514]]))
        #expect(snapshot.urlsByPhotoID == [ids[1]: existing, ids[514]: missing])
    }

    @MainActor
    @Test func diskScanIncludesEveryIdentifierWithTiedSortKeys() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(url: root.appendingPathComponent("scan.store"))
        )
        let date = Date()
        let url = root.appendingPathComponent("missing.jpg")
        var ids = Set<UUID>()
        for _ in 0..<1025 {
            let photo = Photo(filename: "same.jpg", fileURL: url, fileSize: 0, width: 1, height: 1)
            photo.importedAt = date
            container.mainContext.insert(photo)
            ids.insert(photo.id)
        }
        try container.mainContext.save()
        let snapshot = try await LibraryFileScan.shared.read {
            try ExternalFileAvailabilitySnapshot.scan(container: container, previous: [])
        }
        #expect(snapshot.unavailable == ids)
        #expect(Set(snapshot.urlsByPhotoID.keys) == ids)
    }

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
            (missingID, root.appendingPathComponent("missing.jpg")),
        ])

        #expect(
            results == [
                .init(photoID: existingID, state: .available),
                .init(photoID: missingID, state: .unavailable),
            ])
    }
}
