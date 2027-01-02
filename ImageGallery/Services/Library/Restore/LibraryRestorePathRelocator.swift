//
//  LibraryRestorePathRelocator.swift
//  ImageGallery
//
//  Rewrites absolute photo paths inside a verified restore staging copy.
//

import Foundation

/// Only rewrites a verified staging copy. Never reads from the absolute paths
/// stored by the old machine, or falls back to a same-named external file.
nonisolated final class LibraryRestorePathRelocator {
    private let stagingStorage: URL
    private let installedStorage: URL
    private let sourceIsProduction: Bool
    private var originalStorage: URL?

    init(stagingStorage: URL, installedStorage: URL, sourceIsProduction: Bool) {
        self.stagingStorage = stagingStorage.standardizedFileURL
        // Preserve the runtime storage spelling (e.g. /private/tmp versus
        // /tmp). Import recovery uses persisted URL equality, not file IDs.
        self.installedStorage = installedStorage
        self.sourceIsProduction = sourceIsProduction
    }

    func relocate(_ oldURL: URL, directory: String = "Photos") throws -> URL {
        guard oldURL.isFileURL, oldURL.path.hasPrefix("/"),
            !oldURL.pathComponents.contains("..")
        else {
            throw LibraryBackupService.ServiceError.invalidPath(oldURL.path)
        }
        let parts = oldURL.standardizedFileURL.pathComponents
        let candidates = parts.indices.filter { index in
            parts[index] == directory && index < parts.count - 1
                && (!sourceIsProduction || (index > 0 && parts[index - 1] == "ImageGallery"))
        }
        // Ambiguous nested Photos directories require an established root.
        let matches = candidates.filter { index in
            originalStorage == nil
                || URL(fileURLWithPath: NSString.path(withComponents: Array(parts[..<index])))
                    .standardizedFileURL == originalStorage
        }
        guard matches.count == 1, let index = matches.first else {
            throw LibraryBackupService.ServiceError.invalidPath(oldURL.path)
        }
        let sourceRoot = URL(fileURLWithPath: NSString.path(withComponents: Array(parts[..<index])))
            .standardizedFileURL
        originalStorage = sourceRoot
        let suffix = Array(parts[index...])
        let staged = suffix.reduce(stagingStorage) { $0.appendingPathComponent($1) }
        // Validate containment even for a missing source awaiting journal recovery.
        let resolved = staged.resolvingSymlinksInPath().standardizedFileURL.path
        guard resolved.hasPrefix(stagingStorage.resolvingSymlinksInPath().path + "/") else {
            throw LibraryBackupService.ServiceError.invalidPath(oldURL.path)
        }
        return suffix.reduce(installedStorage) { $0.appendingPathComponent($1) }
    }

    func stagedURL(for installedURL: URL) throws -> URL {
        let prefix = installedStorage.path + "/"
        guard installedURL.path.hasPrefix(prefix) else {
            throw LibraryBackupService.ServiceError.invalidPath(installedURL.path)
        }
        return stagingStorage.appendingPathComponent(String(installedURL.path.dropFirst(prefix.count)))
    }

    /// Normalizes the two supported storage layouts before opening SwiftData.
    /// Database artifacts (including external binary storage) retain their names
    /// relative to the selected store rather than being silently dropped.
    static func prepareLayout(root: URL, databaseFilename: String) throws -> Bool {
        let fm = FileManager.default
        let known = ["default.store", "ImageGallery.store"]
        let present = known.filter { fm.fileExists(atPath: root.appendingPathComponent($0).path) }
        guard known.contains(databaseFilename), present.count == 1, let source = present.first else {
            throw LibraryBackupService.ServiceError.invalidPackage
        }
        let sourceIsProduction = source == "default.store"
        if source != databaseFilename {
            // External SwiftData blobs use a store-specific support directory.
            for suffix in ["", "-wal", "-shm"] {
                let from = root.appendingPathComponent(source + suffix)
                if fm.fileExists(atPath: from.path) {
                    try fm.moveItem(at: from, to: root.appendingPathComponent(databaseFilename + suffix))
                }
            }
            for (oldName, newName) in [
                (source, databaseFilename),
                ((source as NSString).deletingPathExtension, (databaseFilename as NSString).deletingPathExtension),
            ] {
                let fromSupport = root.appendingPathComponent(".\(oldName)_SUPPORT")
                if fm.fileExists(atPath: fromSupport.path) {
                    try fm.moveItem(at: fromSupport, to: root.appendingPathComponent(".\(newName)_SUPPORT"))
                }
            }
            let sourceStorage = sourceIsProduction ? root.appendingPathComponent("ImageGallery") : root
            let targetStorage = databaseFilename == "default.store" ? root.appendingPathComponent("ImageGallery") : root
            try fm.createDirectory(at: targetStorage, withIntermediateDirectories: true)
            for name in ["Photos", "PendingDeletion", "ImportOperations", "FileOperations", "OriginalEdits"] {
                let from = sourceStorage.appendingPathComponent(name)
                if fm.fileExists(atPath: from.path) {
                    try fm.moveItem(at: from, to: targetStorage.appendingPathComponent(name))
                }
            }
        }
        return sourceIsProduction
    }
}
