//
//  LibraryRestoreValidationProcess.swift
//  ImageGallery
//
//  Runs restore preflight validation in a short-lived child process.
//

import Foundation

/// SwiftData can keep asynchronous store work alive after a temporary
/// ModelContainer is released. Finish that entire process before moving its
/// database path, so no coordinator can outlive the file it was opened against.
@MainActor
enum LibraryRestoreValidationProcess {
    private static let argument = "--imagegallery-restore-preflight"

    static func validate(
        root: URL, databaseFilename: String, destinationRoot: URL,
        executableURL: URL? = Bundle.main.executableURL
    ) throws {
        guard let executableURL,
            try LibraryRestoreTransaction.permitsValidation(staging: root, root: destinationRoot)
        else {
            throw LibraryBackupService.ServiceError.invalidPackage
        }
        let process = Process()
        process.executableURL = executableURL
        process.arguments = [argument, root.path, databaseFilename, destinationRoot.path]
        // No pipe: CoreData may emit enough diagnostics to block a synchronous
        // reader. Details stay private; the caller reports a failed preflight.
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            throw LibraryBackupService.ServiceError.invalidPackage
        }
    }

    static func runIfRequested() {
        let args = CommandLine.arguments
        guard args.contains(argument) else { return }
        // Invalid worker invocations must fail closed, never launch the normal
        // app and potentially open its default library instead.
        guard args.count == 5, args[1] == argument else { Darwin._exit(64) }
        let staging = URL(fileURLWithPath: args[2], isDirectory: true)
        let destination = URL(fileURLWithPath: args[4], isDirectory: true)
        do {
            guard try LibraryRestoreTransaction.permitsValidation(staging: staging, root: destination) else {
                Darwin._exit(65)
            }
            try LibraryRestoreStoreValidator.validate(
                root: staging, databaseFilename: args[3], destinationRoot: destination,
                retainUntilProcessExit: true
            )
            // save() has returned. Do not run destructors while CoreData's
            // asynchronous store work may still be using its coordinator.
            Darwin._exit(0)
        } catch {
            Darwin._exit(65)
        }
    }
}
