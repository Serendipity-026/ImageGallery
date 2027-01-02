//
//  LibraryRestoreStoreValidator.swift
//  ImageGallery
//
//  Validates a copied staging store before a restore replaces the live library.
//

import Foundation
import SwiftData

/// Opens only a copied staging store, never a user's live library or backup.
/// File hashes alone cannot establish SwiftData schema compatibility.
@MainActor
enum LibraryRestoreStoreValidator {
    private static var workerContainer: ModelContainer?

    static func validate(
        root: URL, databaseFilename: String, destinationRoot: URL? = nil,
        retainUntilProcessExit: Bool = false
    ) throws {
        // Validation-only callers need not relocate. Startup always supplies
        // the final root, never the temporary UUID staging directory.
        let sourceIsProduction = try destinationRoot.map { _ in
            try LibraryRestorePathRelocator.prepareLayout(root: root, databaseFilename: databaseFilename)
        }
        let storeURL = root.appendingPathComponent(databaseFilename)
        guard FileManager.default.fileExists(atPath: storeURL.path) else {
            throw LibraryBackupService.ServiceError.missingFile(databaseFilename)
        }
        try autoreleasepool {
            let container = try makeContainer(
                for: storeURL, retainUntilProcessExit: retainUntilProcessExit
            )
            let context = ModelContext(container)
            context.autosaveEnabled = false
            try verifyFetchableSchema(in: context)
            if let destinationRoot, let sourceIsProduction {
                try relocateStagedLibrary(
                    in: context, root: root, databaseFilename: databaseFilename,
                    destinationRoot: destinationRoot, sourceIsProduction: sourceIsProduction
                )
            }
            try context.save()
        }
    }

    private static func makeContainer(
        for storeURL: URL, retainUntilProcessExit: Bool
    ) throws -> ModelContainer {
        let configuration = ModelConfiguration(
            url: storeURL, allowsSave: true, cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: configuration
        )
        // A worker exits without teardown after save. Keeping the store
        // alive prevents its asynchronous store work outliving it.
        if retainUntilProcessExit { workerContainer = container }
        return container
    }

    private static func verifyFetchableSchema(in context: ModelContext) throws {
        _ = try context.fetchCount(FetchDescriptor<Photo>())
        _ = try context.fetchCount(FetchDescriptor<Folder>())
        _ = try context.fetchCount(FetchDescriptor<Tag>())
        _ = try context.fetchCount(FetchDescriptor<SmartFolder>())
        _ = try context.fetchCount(FetchDescriptor<PhotoMetadata>())
        _ = try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>())
    }

    /// Relocates the validated staging store to its installed location and
    /// verifies every referenced file survived the copy.
    private static func relocateStagedLibrary(
        in context: ModelContext, root: URL, databaseFilename: String,
        destinationRoot: URL, sourceIsProduction: Bool
    ) throws {
        let production = databaseFilename == "default.store"
        let stagingStorage = production ? root.appendingPathComponent("ImageGallery") : root
        let installedStorage =
            production ? destinationRoot.appendingPathComponent("ImageGallery") : destinationRoot
        let relocator = LibraryRestorePathRelocator(
            stagingStorage: stagingStorage, installedStorage: installedStorage,
            sourceIsProduction: sourceIsProduction
        )
        let photos = try context.fetch(FetchDescriptor<Photo>())
        for photo in photos { photo.fileURL = try relocator.relocate(photo.fileURL) }
        // V5 persists the RAW pairing path, so a restore has to move it
        // out of the staging root as well. When the package does not
        // carry the RAW file the pairing is dropped, because a path that
        // still points into the staging directory would fail later in
        // RecycleBinService and on every RAW reveal.
        for photo in photos {
            guard let raw = photo.rawFileURL else { continue }
            let relocatedRaw = try relocator.relocate(raw)
            let stagedRaw = try relocator.stagedURL(for: relocatedRaw)
            photo.rawFileURL =
                FileManager.default.fileExists(atPath: stagedRaw.path)
                ? relocatedRaw : nil
        }
        let pairs = try FileOperationRecoveryJournal.relocateForRestore(
            directory: stagingStorage.appendingPathComponent("FileOperations"),
            relocate: { try relocator.relocate($0, directory: $1) }
        )
        for photo in photos {
            let staged = try relocator.stagedURL(for: photo.fileURL)
            let candidates =
                [staged]
                + (try pairs.filter { $0.photoID == photo.id && $0.source == photo.fileURL }
                    .map { try relocator.stagedURL(for: $0.destination) })
            guard
                try candidates.contains(where: {
                    guard FileManager.default.fileExists(atPath: $0.path) else { return false }
                    let values = try $0.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                    return values.isRegularFile == true && values.isSymbolicLink != true
                })
            else {
                throw LibraryBackupService.ServiceError.missingFile(photo.filename)
            }
            // Packages enumerate files, so an empty original parent
            // can disappear during an interrupted nested rename. Its
            // verified counterpart above permits recovery, not loss.
            try FileManager.default.createDirectory(
                at: staged.deletingLastPathComponent(), withIntermediateDirectories: true
            )
        }
    }
}
