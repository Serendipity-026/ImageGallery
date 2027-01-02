//
//  AppleScriptCommands+AddTag.swift
//  ImageGallery
//
//  AppleScript `add tag` command.
//  AppleScript: tell application "ImageGallery" to add tag "vacation" to photo 1
//  Behavior: adds a tag to the currently selected photo (creates the tag if missing).
//  Bridge: ExternalCommandBridge.addTag.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — AddTagCommand superclass
//    - ExternalCommandBridge — typed cross-framework request
//    - ContentViewModel.handleExternalCommand — main-window routing
//

import AppKit
import Foundation
import os

@objc(AddTagCommand)
nonisolated final class AddTagCommand: NSScriptCommand {
    private func _performMain() -> Int {

        // nil → -1701; wrong type → -1708.
        let name: String
        switch AppleScriptParameters.text(directParameter) {
        case .missing:
            Logger.app.error("AddTagCommand missing directParameter")
            setScriptError(.parameterMissing, message: "add tag command requires a tag name")
            return 0
        case .wrongType(let actualType):
            Logger.app.error("AddTagCommand cannot parse directParameter \(actualType)")
            setScriptError(.generalError, message: "add tag requires a text string, got \(actualType)")
            return 0
        case .value(let value):
            name = value
        }

        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            // Empty after trimming → -1701.
            Logger.app.error("AddTagCommand name is empty")
            setScriptError(.parameterMissing, message: "Tag name cannot be empty or whitespace")
            return 0
        }

        Logger.app.info("AddTagCommand name=\(trimmed, privacy: .private)")
        ExternalCommandBridge.post(.addTag(trimmed))
        return 0  // ContentView returns no photo count; AppleScript receives 0.

    }

    override func performDefaultImplementation() -> Any? {
        return _performMain()
    }
}
