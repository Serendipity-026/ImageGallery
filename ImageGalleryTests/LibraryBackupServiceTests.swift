import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@Suite("NP-901 library backup", .serialized)
struct LibraryBackupServiceTests {
    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func roundTripPreservesStoreOriginalsSettingsAndHashes() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Photos", isDirectory: true), withIntermediateDirectories: true)
        try Data("database-with-albums-tags-ratings-notes-trash".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        try Data([0, 1, 2, 3, 4]).write(to: root.appendingPathComponent("Photos/original.jpg"))
        try Data("settings".utf8).write(to: root.appendingPathComponent("LibrarySettings.plist"))
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)

        let report = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        #expect(report.fileCount == 3)
        try FileManager.default.removeItem(at: root)
        _ = try LibraryBackupService.restoreBackup(at: backup, libraryRoot: root)

        #expect(try Data(contentsOf: root.appendingPathComponent("ImageGallery.store")) == Data("database-with-albums-tags-ratings-notes-trash".utf8))
        #expect(try Data(contentsOf: root.appendingPathComponent("Photos/original.jpg")) == Data([0, 1, 2, 3, 4]))
        #expect(try Data(contentsOf: root.appendingPathComponent("LibrarySettings.plist")) == Data("settings".utf8))
    }

    @Test func manifestUsesV4AndStillAcceptsLegacyBackupStamp() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("store".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)

        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        let current = try LibraryBackupService.verifyPackage(at: backup)
        #expect(current.schemaVersion == "4.0.0")

        let legacy = LibraryBackupService.Manifest(
            formatVersion: current.formatVersion,
            schemaVersion: "2.0.0",
            createdAt: current.createdAt,
            files: current.files,
            totalByteCount: current.totalByteCount
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(legacy).write(
            to: backup.appendingPathComponent("manifest.json"),
            options: .atomic
        )
        #expect(try LibraryBackupService.verifyPackage(at: backup).schemaVersion == "2.0.0")
    }

    @Test func damagedPackageDoesNotChangeCurrentLibrary() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = root.appendingPathComponent("ImageGallery.store")
        try Data("current".utf8).write(to: store)
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        try Data("corrupt".utf8).write(to: backup.appendingPathComponent("Library/ImageGallery.store"))

        #expect(throws: LibraryBackupService.ServiceError.self) {
            try LibraryBackupService.restoreBackup(at: backup, libraryRoot: root)
        }
        #expect(try Data(contentsOf: store) == Data("current".utf8))
    }

    @Test func verificationRejectsOversizedManifestBeforeDecoding() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("store".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)

        try Data(repeating: 0, count: 16 * 1024 * 1024 + 1).write(
            to: backup.appendingPathComponent("manifest.json")
        )

        #expect(throws: LibraryBackupService.ServiceError.resourceLimitExceeded) {
            try LibraryBackupService.verifyPackage(at: backup)
        }
    }

    @Test func verificationRejectsEntrySizeAndPathDepthBeforePayloadTraversal() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("store".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        let current = try LibraryBackupService.verifyPackage(at: backup)
        let digest = String(repeating: "0", count: 64)

        let oversized = LibraryBackupService.Manifest(
            formatVersion: current.formatVersion,
            schemaVersion: current.schemaVersion,
            createdAt: current.createdAt,
            files: [.init(path: "ImageGallery.store", byteCount: 16 * 1024 * 1024 * 1024 + 1, sha256: digest)],
            totalByteCount: 16 * 1024 * 1024 * 1024 + 1
        )
        try writeManifest(oversized, to: backup)
        #expect(throws: LibraryBackupService.ServiceError.resourceLimitExceeded) {
            try LibraryBackupService.verifyPackage(at: backup)
        }

        let deepPath = Array(repeating: "nested", count: 17).joined(separator: "/") + "/store"
        let tooDeep = LibraryBackupService.Manifest(
            formatVersion: current.formatVersion,
            schemaVersion: current.schemaVersion,
            createdAt: current.createdAt,
            files: [.init(path: deepPath, byteCount: 0, sha256: digest)],
            totalByteCount: 0
        )
        try writeManifest(tooDeep, to: backup)
        #expect(throws: LibraryBackupService.ServiceError.invalidPath(deepPath)) {
            try LibraryBackupService.verifyPackage(at: backup)
        }
    }

    @Test func cancellationLeavesDestinationAndCurrentLibraryUntouched() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("current".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)

        #expect(throws: LibraryBackupService.ServiceError.cancelled) {
            try LibraryBackupService.createBackup(libraryRoot: root, destination: backup, isCancelled: { true })
        }
        #expect(!FileManager.default.fileExists(atPath: backup.path))
        #expect(try Data(contentsOf: root.appendingPathComponent("ImageGallery.store")) == Data("current".utf8))
    }

    @Test func insufficientSpaceAndInstallFailureNeverReplaceCurrentLibrary() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let source = base.appendingPathComponent("Source", isDirectory: true)
        let current = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: current, withIntermediateDirectories: true)
        try Data("replacement".utf8).write(to: source.appendingPathComponent("ImageGallery.store"))
        let currentStore = current.appendingPathComponent("ImageGallery.store")
        try Data("current".utf8).write(to: currentStore)
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        _ = try LibraryBackupService.createBackup(libraryRoot: source, destination: backup)

        #expect(throws: LibraryBackupService.ServiceError.self) {
            try LibraryBackupService.restoreBackup(
                at: backup,
                libraryRoot: current,
                availableCapacity: { _ in 0 }
            )
        }
        #expect(try Data(contentsOf: currentStore) == Data("current".utf8))

        struct InjectedFailure: Error {}
        #expect(throws: InjectedFailure.self) {
            try LibraryBackupService.restoreBackup(
                at: backup,
                libraryRoot: current,
                beforeReplacementInstall: { throw InjectedFailure() }
            )
        }
        #expect(try Data(contentsOf: currentStore) == Data("current".utf8))
    }

    @Test func preferencesAreAllowlistedAndRestoredBeforeSettingsInitialize() throws {
        let suite = "LibraryBackupServiceTests.\(UUID().uuidString)"
        let source = try #require(UserDefaults(suiteName: suite + ".source"))
        let destination = try #require(UserDefaults(suiteName: suite + ".destination"))
        defer {
            source.removePersistentDomain(forName: suite + ".source")
            destination.removePersistentDomain(forName: suite + ".destination")
        }
        source.set(110.0, forKey: UserDefaultsKeys.thumbnailSize)
        source.set(false, forKey: UserDefaultsKeys.copyOnImport)
        source.set("must-not-back-up", forKey: "IMAGEGALLERY_UI_TEST")

        let data = try LibraryBackupPreferences.encode(from: source)
        try LibraryBackupPreferences.apply(data, to: destination)

        #expect(destination.double(forKey: UserDefaultsKeys.thumbnailSize) == 110)
        #expect(destination.object(forKey: UserDefaultsKeys.copyOnImport) as? Bool == false)
        #expect(destination.object(forKey: "IMAGEGALLERY_UI_TEST") == nil)
    }

    @Test func scheduledRestoreIsConsumedOnceAndAppliesPreferences() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let sourceRoot = base.appendingPathComponent("Source", isDirectory: true)
        let currentRoot = base.appendingPathComponent("Current", isDirectory: true)
        try FileManager.default.createDirectory(at: sourceRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: currentRoot, withIntermediateDirectories: true)
        try Data("restored-store".utf8).write(to: sourceRoot.appendingPathComponent("ImageGallery.store"))
        try Data("current-store".utf8).write(to: currentRoot.appendingPathComponent("ImageGallery.store"))

        let suite = "LibraryRestoreCoordinatorTests.\(UUID().uuidString)"
        let sourceDefaults = try #require(UserDefaults(suiteName: suite + ".source"))
        let restoredDefaults = try #require(UserDefaults(suiteName: suite + ".restored"))
        defer {
            sourceDefaults.removePersistentDomain(forName: suite + ".source")
            restoredDefaults.removePersistentDomain(forName: suite + ".restored")
        }
        sourceDefaults.set(240.0, forKey: UserDefaultsKeys.thumbnailSize)
        let preferences = try LibraryBackupPreferences.encode(from: sourceDefaults)
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        _ = try LibraryBackupService.createBackup(
            libraryRoot: sourceRoot,
            destination: backup,
            preferencesData: preferences
        )

        try LibraryRestoreCoordinator.scheduleRestore(packageURL: backup, libraryRoot: currentRoot)
        let report = try #require(LibraryRestoreCoordinator.consumePendingRestore(
            libraryRoot: currentRoot,
            defaults: restoredDefaults
        ))

        #expect(report.restored)
        #expect(try Data(contentsOf: currentRoot.appendingPathComponent("ImageGallery.store")) == Data("restored-store".utf8))
        #expect(restoredDefaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 240)
        #expect(LibraryRestoreCoordinator.consumePendingRestore(libraryRoot: currentRoot, defaults: restoredDefaults) == nil)
    }

    @MainActor
    @Test func realSwiftDataLibrarySurvivesBackupClearRestoreAndReopen() throws {
        let base = try temporaryDirectory(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Library", isDirectory: true)
        let backup = base.appendingPathComponent("Library.imagegallerybackup", isDirectory: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Photos", isDirectory: true), withIntermediateDirectories: true)
        let original = root.appendingPathComponent("Photos/original.jpg")
        let originalData = Data([0xFF, 0xD8, 0xFF, 0xD9])
        try originalData.write(to: original)

        try createPersistentFixture(at: root, original: original)
        _ = try LibraryBackupService.createBackup(libraryRoot: root, destination: backup)
        try FileManager.default.removeItem(at: root)
        _ = try LibraryBackupService.restoreBackup(at: backup, libraryRoot: root)

        try verifyRestoredFixture(at: root, originalData: originalData)
    }

    @MainActor
    private func verifyRestoredFixture(at root: URL, originalData: Data) throws {
        let container = try persistentContainer(at: root)
        let context = container.mainContext
        let photos = try context.fetch(FetchDescriptor<Photo>())
        let folders = try context.fetch(FetchDescriptor<Folder>())
        let tags = try context.fetch(FetchDescriptor<ImageGallery.Tag>())
        let metadataRecords = try context.fetch(FetchDescriptor<PhotoMetadata>())
        let memberships = try context.fetch(FetchDescriptor<PhotoAlbumMembership>())
        let photo = try #require(photos.first)
        #expect(photos.count == 1)
        #expect(folders.map(\.name) == ["Archive"])
        #expect(tags.map { $0.name } == ["Important"])
        #expect(photo.folder?.name == "Archive")
        #expect(photo.tags.map { $0.name } == ["Important"])
        #expect(photo.rating == 4)
        #expect(photo.note == "Preserved note")
        #expect(photo.trashedAt != nil)
        #expect(photo.fileHash == "fixture-sha256")
        let metadata = try #require(metadataRecords.first)
        #expect(metadata.photoID == photo.id)
        #expect(metadata.camera == "Canon EOS R5")
        #expect(metadata.capturedAt == Date(timeIntervalSince1970: 1_650_000_000))
        #expect(memberships.count == 1)
        #expect(memberships.first?.photoID == photo.id)
        #expect(memberships.first?.albumID == folders.first?.id)
        #expect(try Data(contentsOf: photo.fileURL) == originalData)
    }

    private func writeManifest(_ manifest: LibraryBackupService.Manifest, to backup: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(
            to: backup.appendingPathComponent("manifest.json"),
            options: .atomic
        )
    }

    @MainActor
    private func createPersistentFixture(at root: URL, original: URL) throws {
        let container = try persistentContainer(at: root)
        let context = container.mainContext
        let folder = Folder(name: "Archive")
        let tag = ImageGallery.Tag(name: "Important")
        let photo = Photo(filename: "original.jpg", fileURL: original, fileSize: 4, width: 1, height: 1)
        photo.folder = folder
        photo.tags = [tag]
        photo.rating = 4
        photo.note = "Preserved note"
        photo.trashedAt = Date(timeIntervalSince1970: 1_700_000_000)
        photo.fileHash = "fixture-sha256"
        context.insert(folder)
        context.insert(tag)
        context.insert(photo)
        context.insert(PhotoMetadata(
            photoID: photo.id,
            capturedAt: Date(timeIntervalSince1970: 1_650_000_000),
            captureDateSource: .exifOriginal,
            originalTimeZoneOffsetMinutes: 480,
            originalDateTimeText: "2022:04:15 13:20:00",
            camera: "Canon EOS R5"
        ))
        context.insert(PhotoAlbumMembership(photoID: photo.id, albumID: folder.id))
        try context.save()
    }

    private func persistentContainer(at root: URL) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: ImageGallerySchemaV4.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(url: root.appendingPathComponent("ImageGallery.store"))
        )
    }
}
