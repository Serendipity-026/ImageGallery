//
//  AppleScriptCommands+Search.swift
//  ImageGallery
//
//  AppleScript `search` command.
//  AppleScript: tell application "ImageGallery" to search "beach"
//  Behavior: sets the sidebar search text (model.grid.searchText).
//  Bridge: ExternalCommandBridge.search.
//  search accepts an empty string (clears the search) but not nil.
//
//  Related symbols:
//    - NSScriptCommand (AppKit) — SearchCommand superclass
//    - ExternalCommandBridge — typed cross-framework request
//    - ContentViewModel.handleExternalCommand — main-window routing
//

import AppKit
import Foundation
import os

@objc(SearchCommand)
nonisolated final class SearchCommand: NSScriptCommand {
    override func performDefaultImplementation() -> Any? {
        // search accepts an empty string (clears the search) but not nil.
        guard let directParameter = directParameter else {
            Logger.app.error("SearchCommand missing directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }
        let query: String
        switch AppleScriptParameters.text(directParameter) {
        case .value(let value):
            query = value
        case .wrongType(let actualType):
            // Wrong type → -1708 general error.
            Logger.app.error("SearchCommand cannot parse directParameter \(actualType)")
            setScriptError(.generalError, message: "search requires a text string, got \(actualType)")
            return ""
        case .missing:
            Logger.app.error("SearchCommand missing directParameter")
            setScriptError(.parameterMissing, message: "search command requires a query string (empty to clear)")
            return ""
        }

        Logger.app.info("SearchCommand query=\(query, privacy: .private)")
        ExternalCommandBridge.post(.search(query))
        return query
    }
}
