//
//  AppleScriptCommands+CreateFolder.swift
//  ImageGallery
//
//  AppleScript `create folder` command.
//  AppleScript: tell application "ImageGallery" to create folder "Vacation 2026"
//  Behavior: creates a folder with the given name directly, skipping the interactive alert.
//  Bridge: ExternalCommandBridge.createFolder.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — CreateFolderCommand superclass
//    - ExternalCommandBridge — typed cross-framework request
//    - ContentViewModel.handleExternalCommand — main-window routing
//

import AppKit
import Foundation
import os

@objc(CreateFolderCommand)
nonisolated final class CreateFolderCommand: NSScriptCommand {
    private func _performMain() -> Int {

        // directParameter = nil → -1701; wrong type → -1708.
        let name: String
        switch AppleScriptParameters.text(directParameter) {
        case .missing:
            Logger.app.error("CreateFolderCommand missing directParameter")
            setScriptError(.parameterMissing, message: "create folder command requires a folder name")
            return 0
        case .wrongType(let actualType):
            Logger.app.error("CreateFolderCommand cannot parse directParameter \(actualType)")
            setScriptError(.generalError, message: "create folder requires a text string, got \(actualType)")
            return 0
        case .value(let value):
            name = value
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // Empty after trimming → -1701.
            Logger.app.error("CreateFolderCommand name is empty")
            setScriptError(.parameterMissing, message: "Folder name cannot be empty or whitespace")
            return 0
        }

        Logger.app.info("CreateFolderCommand name=\(trimmed, privacy: .private)")
        ExternalCommandBridge.post(.createFolder(trimmed))
        // ContentView returns no folder name; AppleScript receives 0 as the synchronous completion signal.
        return 0

    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
