//
//  AppleScriptCommands+Open.swift
//  ImageGallery
//
//  AppleScript `open` command.
//  AppleScript: tell application "ImageGallery" to open POSIX file "/x/y.jpg"
//  Behavior: re-routes file URLs through the imagegallery:// URL scheme.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — OpenCommand superclass
//    - imagegallery:// URL scheme handler (ImageGalleryApp) — consumed by ContentView
//    - AppleScriptErrorCode.parameterMissing (-1701) — raised when directParameter is missing
//

import AppKit
import Foundation
import os

@objc(OpenCommand)
nonisolated final class OpenCommand: NSScriptCommand {
    private func _performMain() -> [URL] {
        // Missing directParameter → -1701 parameter missing.
        guard let directParameter = directParameter else {
            Logger.app.error("OpenCommand missing directParameter")
            setScriptError(.parameterMissing, message: "open command requires a file path or list of files")
            return []
        }
        // Parse the file URLs (a single file or a list of files).
        let urls = AppleScriptParameters.fileURLs(directParameter)

        // Check every URL exists; a missing one → -43 file not found.
        if let missing = AppleScriptParameters.firstMissingFile(in: urls) {
            Logger.app.error("OpenCommand file not found: \(missing.path, privacy: .private)")
            setScriptError(.fileNotFound, message: "File not found: \(missing.path)")
            return []
        }

        Logger.app.info("OpenCommand urls=\(urls.count)")

        // Persist a typed request for a window created after this command, and
        // notify an already-open main window immediately.
        if let firstURL = urls.first {
            PendingPhotoOpenRequestStore.save(.managedFileURL(firstURL))
            ExternalCommandBridge.post(.openManagedFile(firstURL))
            Logger.app.info("OpenCommand queued managed file URL")
        }
        return urls
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
