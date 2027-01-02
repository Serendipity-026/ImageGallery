//
//  AppleScriptCommands.swift
//  ImageGallery
//
//  Shared AppleScript command infrastructure.
//
//  Supports 7 commands: open / import / set rating / select / search / create folder / add tag.
//
//  Bridge strategy:
//    1. The .sdef dictionary (ImageGallery.sdef) declares the 7 commands.
//    2. NSScriptCommand subclasses (+Xxx files) parse arguments in performDefaultImplementation().
//    3. Each subclass passes a typed request to ExternalCommandBridge.
//    4. The main window model routes requests to the grid / import sub-models.
//
//  This file keeps only shared infrastructure: the AppleScriptErrorCode enum,
//  the NSScriptCommand helper, and the Notification.Name bridge. Each command
//  class lives in its own +Xxx file.
//
//  Related symbols:
//    - 7 command classes (Views/Services/AppleScriptCommands+{Open,Import,SetRating,Select,Search,CreateFolder,AddTag}.swift)
//    - AppleScriptErrorCode (this file) — error codes shared by the 7 commands
//    - NSScriptCommand extension (this file) — setScriptError bridge helper
//    - ExternalCommandBridge — narrow bridge from AppKit / Apple Events to SwiftUI
//

@preconcurrency import AppKit
import Foundation
import os

// MARK: - AppleScript Error Codes
// AppleScriptErrorCode shared by the 7 commands.
// macOS standard Apple Event error codes (-43 / -1728 / -1701 / -1708, etc.)
// plus app-specific codes (-100 / -101). AppleScript can read the number and
// message through try/catch:
//   try
//     tell application "ImageGallery" to import POSIX file "/nonexistent.jpg"
//   on error errMsg number errNum
//     return "Error: " & errMsg & " (" & errNum & ")"
//   end try
//   → "Error: File not found (/nonexistent.jpg) (-43)"
//
// Aligned with the standard macOS Photos AppleScript dictionary:
//   Photos import file not found → -43 (FnfErr)
//   Photos photo/album not found → -1728 (ErrAEEventNotHandled)
//   Photos parameter missing → -1701 (ErrAEParamMissed)
enum AppleScriptErrorCode: Int {
    /// -43 file not found (FnfErr) — the POSIX file path does not exist.
    case fileNotFound = -43
    /// -1728 can't get reference (ErrAEEventNotHandled) — photo / tag / folder does not exist.
    case objectNotFound = -1728
    /// -1701 parameter missing (ErrAEParamMissed) — AppleScript directParameter is missing.
    case parameterMissing = -1701
    /// -1708 general AE error (ErrAECantHandle) — any other unclassified error.
    case generalError = -1708
    /// -100 app-specific: no single selection (aligned with Photos' rating command).
    ///   Photos `set rating of photo 1 to 5` returns -1728 when photo 1 does not exist.
    ///   Our `set rating` takes no photo reference and rates the current single
    ///   selection; failure cases: 0 selected or multiple selected → -100.
    case noSelection = -100
    /// -101 app-specific: rating value out of range (outside 0-5).
    case ratingOutOfRange = -101
}

extension NSScriptCommand {
    /// Sets the AppleScript error code and message together.
    /// NSScriptCommand performDefaultImplementation is a nonisolated override.
    /// AppKit normally invokes it on the main thread, but Swift Testing can run
    /// this path from a background thread; switch to the main queue synchronously
    /// before touching AppKit properties instead of falsely assuming MainActor.
    nonisolated func setScriptError(_ code: AppleScriptErrorCode, message: String) {
        let applyError = {
            // These Objective-C properties are KVC-compliant. Accessing them
            // through KVC keeps this synchronous bridge usable by AppKit's
            // nonisolated override while execution is confined to main.
            self.setValue(NSNumber(value: code.rawValue), forKey: "scriptErrorNumber")
            self.setValue(message, forKey: "scriptErrorString")
        }

        if Thread.isMainThread {
            applyError()
        } else {
            DispatchQueue.main.sync(execute: applyError)
        }
    }
}
