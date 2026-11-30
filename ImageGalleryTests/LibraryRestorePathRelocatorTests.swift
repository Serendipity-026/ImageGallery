import Foundation
import Testing
@testable import ImageGallery

@Suite("Library restore path relocation", .serialized)
struct LibraryRestorePathRelocatorTests {
    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("RestoreReloc_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func relocator(_ base: URL, production: Bool) -> LibraryRestorePathRelocator {
        LibraryRestorePathRelocator(
            stagingStorage: base.appendingPathComponent("staging", isDirectory: true),
            installedStorage: base.appendingPathComponent("installed", isDirectory: true),
            sourceIsProduction: production
        )
    }

    @Test func productionLayoutKeepsPhotosAndNestedSuffix() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let url = try relocator(base, production: true)
            .relocate(URL(fileURLWithPath: "/Users/alice/ImageGallery/Photos/2024/a.jpg"))
        #expect(url.path == base.appendingPathComponent("installed/Photos/2024/a.jpg").path)
    }

    @Test func productionLayoutRequiresTheImageGalleryParent() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try relocator(base, production: true)
                .relocate(URL(fileURLWithPath: "/Users/alice/Photos/a.jpg"))
        }
    }

    @Test func nonProductionLayoutMatchesASinglePhotosDirectory() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let url = try relocator(base, production: false)
            .relocate(URL(fileURLWithPath: "/var/folders/lib/Photos/p.jpg"))
        #expect(url.path == base.appendingPathComponent("installed/Photos/p.jpg").path)
    }

    @Test func ambiguousNestedPhotosDirectoriesFailClosed() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try relocator(base, production: false)
                .relocate(URL(fileURLWithPath: "/tmp/Photos/Photos/a.jpg"))
        }
    }

    @Test func firstRelocationPinsTheSourceRootForLaterFiles() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let url = relocator(base, production: false)
        let first = try url.relocate(URL(fileURLWithPath: "/tmp/lib/Photos/a.jpg"))
        #expect(first.path == base.appendingPathComponent("installed/Photos/a.jpg").path)
        let second = try url.relocate(URL(fileURLWithPath: "/tmp/lib/Photos/b.jpg"))
        #expect(second.path == base.appendingPathComponent("installed/Photos/b.jpg").path)
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try url.relocate(URL(fileURLWithPath: "/tmp/other/Photos/c.jpg"))
        }
    }

    @Test func unsafeOrRelativeStoredPathsAreRejected() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let relocator = relocator(base, production: false)
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try relocator.relocate(URL(string: "https://example.com/Photos/relative.jpg")!)
        }
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try relocator.relocate(URL(fileURLWithPath: "/tmp/lib/Photos/../Photos/a.jpg"))
        }
    }

    @Test func stagedURLMapsInstalledPathsAndRejectsOutsiders() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let relocator = relocator(base, production: false)
        let installed = base.appendingPathComponent("installed/Photos/a.jpg")
        #expect(try relocator.stagedURL(for: installed).path
            == base.appendingPathComponent("staging/Photos/a.jpg").path)
        #expect(throws: LibraryBackupService.ServiceError.self) {
            _ = try relocator.stagedURL(for: base.appendingPathComponent("elsewhere/a.jpg"))
        }
    }

    @Test func prepareLayoutMigratesTheProductionStoreLayout() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent(".default_SUPPORT", isDirectory: true), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("ImageGallery/Photos", isDirectory: true), withIntermediateDirectories: true)
        try Data("store".utf8).write(to: root.appendingPathComponent("default.store"))
        try Data("wal".utf8).write(to: root.appendingPathComponent("default.store-wal"))
        try Data("photo".utf8).write(to: root.appendingPathComponent("ImageGallery/Photos/a.jpg"))

        let wasProduction = try LibraryRestorePathRelocator.prepareLayout(
            root: root, databaseFilename: "ImageGallery.store"
        )

        #expect(wasProduction)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("ImageGallery.store").path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("ImageGallery.store-wal").path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("default.store").path) == false)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent(".ImageGallery_SUPPORT").path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("Photos/a.jpg").path))
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("ImageGallery/Photos").path) == false)
    }

    @Test func prepareLayoutKeepsAnAlreadyMatchingStore() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("store".utf8).write(to: root.appendingPathComponent("ImageGallery.store"))
        let wasProduction = try LibraryRestorePathRelocator.prepareLayout(
            root: root, databaseFilename: "ImageGallery.store"
        )
        #expect(wasProduction == false)
        #expect(FileManager.default.fileExists(atPath: root.appendingPathComponent("ImageGallery.store").path))
    }

    @Test func prepareLayoutRejectsMissingAmbiguousOrUnknownStores() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let empty = base.appendingPathComponent("Empty", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        #expect(throws: LibraryBackupService.ServiceError.invalidPackage) {
            _ = try LibraryRestorePathRelocator.prepareLayout(root: empty, databaseFilename: "ImageGallery.store")
        }
        #expect(throws: LibraryBackupService.ServiceError.invalidPackage) {
            _ = try LibraryRestorePathRelocator.prepareLayout(root: empty, databaseFilename: "Other.store")
        }
        let both = base.appendingPathComponent("Both", isDirectory: true)
        try FileManager.default.createDirectory(at: both, withIntermediateDirectories: true)
        try Data([1]).write(to: both.appendingPathComponent("default.store"))
        try Data([2]).write(to: both.appendingPathComponent("ImageGallery.store"))
        #expect(throws: LibraryBackupService.ServiceError.invalidPackage) {
            _ = try LibraryRestorePathRelocator.prepareLayout(root: both, databaseFilename: "ImageGallery.store")
        }
    }
}
