//
//  AppleScriptCommands+SetRating.swift
//  ImageGallery
//
//  AppleScript `set rating` command.
//  AppleScript: tell application "ImageGallery" to set rating of photo 1 to 5
//  Behavior: rates the current single-selected photo through ContentViewModel.
//  Bridge: ExternalCommandBridge.setRating.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — SetRatingCommand superclass
//    - ExternalCommandBridge — typed cross-framework request
//    - ContentViewModel.handleExternalCommand — main-window routing
//

import AppKit
import Foundation
import os

@objc(SetRatingCommand)
nonisolated final class SetRatingCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // Missing directParameter → -1701 parameter missing.
        guard let directParameter = directParameter else {
            Logger.app.error("SetRatingCommand missing directParameter")
            setScriptError(.parameterMissing, message: "set rating command requires a rating value (0-5)")
            return nil
        }
        // Parse the rating integer (0-5).
        let rating: Int
        if let int = directParameter as? Int {
            rating = int
        } else if let str = directParameter as? String, let int = Int(str) {
            rating = int
        } else if let descriptor = directParameter as? NSAppleEventDescriptor {
            rating = Int(descriptor.int32Value)
        } else {
            // Unparseable (not an int / string / descriptor) → -1708 general error.
            Logger.app.error("SetRatingCommand cannot parse directParameter \(type(of: directParameter))")
            setScriptError(
                .generalError, message: "set rating requires an integer value, got \(type(of: directParameter))")
            return nil
        }

        // Rating out of range → -101 rating out of range.
        guard rating >= 0 && rating <= 5 else {
            Logger.app.error("SetRatingCommand rating \(rating) out of range (0-5)")
            setScriptError(.ratingOutOfRange, message: "Rating must be 0-5, got \(rating)")
            return nil
        }

        Logger.app.info("SetRatingCommand rating=\(rating)")

        ExternalCommandBridge.post(.setRating(rating))
        return rating
    }
}
