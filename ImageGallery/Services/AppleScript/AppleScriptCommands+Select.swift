//
//  AppleScriptCommands+Select.swift
//  ImageGallery
//
//  AppleScript `select` command.
//  AppleScript: tell application "ImageGallery" to select "UUID-string"
//  Behavior: stores a pending photo id that ContentView consumes in onAppear.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — SelectCommand superclass
//    - UserDefaults pending photo bridge key
//    - ContentView.onAppear — consumes the pending photo id from UserDefaults
//

import AppKit
import Foundation
import os

@objc(SelectCommand)
nonisolated final class SelectCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // Missing directParameter → -1701 parameter missing.
        guard let directParameter = directParameter else {
            Logger.app.error("SelectCommand missing directParameter")
            setScriptError(.parameterMissing, message: "select command requires a photo ID (UUID)")
            return false
        }
        // directParameter is not a String → -1708 general error.
        guard let photoId = directParameter as? String else {
            Logger.app.error("SelectCommand directParameter is not a String")
            setScriptError(.generalError, message: "select requires a string UUID, got \(type(of: directParameter))")
            return false
        }
        // Malformed UUID → -1728 object not found; fail early so AppleScript gets feedback.
        guard let id = UUID(uuidString: photoId) else {
            Logger.app.error("SelectCommand photoId is not a valid UUID: \(photoId, privacy: .private)")
            setScriptError(.objectNotFound, message: "Invalid UUID: \(photoId)")
            return false
        }

        Logger.app.info("SelectCommand photoId=\(photoId, privacy: .public)")
        PendingPhotoOpenRequestStore.save(.photoID(id))
        ExternalCommandBridge.post(.selectPhoto(id))
        return true
    }
}
