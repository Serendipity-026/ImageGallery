import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct RestoreStartupSafetyTests {
    @Test func legacyRequestCannotRunWhenDeletionPermissionReturns() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let root = base.appendingPathComponent("Current")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let request = LibraryRestoreCoordinator.requestURL(for: root)
        let data = try JSONSerialization.data(withJSONObject: [
            "version": 1, "packagePath": "legacy", "packageBookmark": Data().base64EncodedString()
        ])
        try data.write(to: request)
        let blocked = LibraryRestoreCoordinator.consumePendingRestore(libraryRoot: root) { _ in
            throw CocoaError(.fileWriteNoPermission)
        }
        #expect(blocked?.restored == false)
        #expect(fm.fileExists(atPath: request.path))
        let retired = try #require(LibraryRestoreCoordinator.consumePendingRestore(libraryRoot: root))
        #expect(!retired.restored)
        #expect(retired.message == String(localized: "restoreLegacyRequest"))
        #expect(!fm.fileExists(atPath: request.path))
        #expect(LibraryRestoreCoordinator.consumePendingRestore(libraryRoot: root) == nil)
    }

    @Test(arguments: [false, true])
    func interruptedRestoreUsesRetentionOfSurvivingLibrary(afterCommit: Bool) async throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? fm.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let key = UserDefaultsKeys.trashRetentionDays
        let defaults = FakeUserDefaults()
        defaults.set(90, forKey: key)
        let storage = PhotoStorage(rootDirectory: root)
        let file = storage.photosDirectory.appendingPathComponent("seven-days.jpg")
        try Data("original".utf8).write(to: file)
        let id = UUID()
        try LibraryRestoreTransaction.begin(root: root, id: id)
        try fm.moveItem(at: root, to: LibraryRestoreTransaction.previousURL(for: root, id: id))
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let backup = FakeUserDefaults()
        backup.set(1, forKey: key)
        let plist = root.appendingPathComponent(LibraryBackupPreferences.fileName)
        try LibraryBackupPreferences.encode(from: backup).write(to: plist)
        try LibraryRestoreTransaction.markInstalled(root: root)
        if afterCommit {
            do {
                try LibraryRestoreTransaction.commit(root: root) { throw CancellationError() }
                Issue.record("Expected interruption after durable commit")
            } catch is CancellationError {}
        }
        #expect(defaults.integer(forKey: key) == 90)
        try LibraryRestoreTransaction.recover(root: root) {
            _ = try LibraryRestoreCoordinator.finishPreferences(root: root, defaults: defaults)
        }
        let days = UserSettings(defaults: defaults).trashRetentionDays
        #expect(days == (afterCommit ? 1 : 90))
        #expect(!fm.fileExists(atPath: plist.path))
        guard !afterCommit else { return }

        let container = try ModelContainer(
            for: Photo.self, Folder.self, Tag.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let photo = Photo(filename: "seven-days.jpg", fileURL: file, fileSize: 8, width: 1, height: 1)
        photo.trashedAt = Date().addingTimeInterval(-7 * TimeConstants.secondsPerDay)
        context.insert(photo)
        try context.save()
        await RecycleBinService(storage: storage, modelContext: context).purgeExpired(retentionDays: days)
        #expect(try context.fetchCount(FetchDescriptor<Photo>()) == 1)
        #expect(try Data(contentsOf: file) == Data("original".utf8))
    }
}
