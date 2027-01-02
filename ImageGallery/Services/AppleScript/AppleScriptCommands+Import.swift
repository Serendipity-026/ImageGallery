//
//  AppleScriptCommands+Import.swift
//  ImageGallery
//
//  AppleScript `import` command.
//  AppleScript: tell application "ImageGallery" to import POSIX file "/x/y.jpg"
//  Behavior: calls ContentViewModel.startImport, which copies files into PhotoStorage.
//  Bridge: ExternalCommandBridge.importFiles.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — ImportCommand superclass
//    - ExternalCommandBridge — typed cross-framework request
//    - ContentViewModel.handleExternalCommand — main-window routing
//

import AppKit
import Foundation
import os

@objc(ImportCommand)
nonisolated final class ImportCommand: NSScriptCommand {
    private func _performMain() -> Int {
        // Missing directParameter → -1701 parameter missing.
        guard let directParameter = directParameter else {
            Logger.app.error("ImportCommand missing directParameter")
            setScriptError(.parameterMissing, message: "import command requires a file path or list of files")
            return 0
        }
        // Parse the file URL list (same pattern as OpenCommand).
        let urls = AppleScriptParameters.fileURLs(directParameter)

        // Check every URL exists; a missing one → -43 file not found.
        if let missing = AppleScriptParameters.firstMissingFile(in: urls) {
            Logger.app.error("ImportCommand file not found: \(missing.path, privacy: .private)")
            setScriptError(.fileNotFound, message: "File not found: \(missing.path)")
            return 0
        }

        Logger.app.info("ImportCommand urls=\(urls.count)")

        ExternalCommandBridge.post(.importFiles(urls))
        return urls.count
    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
