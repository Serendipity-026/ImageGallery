//
//  GridSidebarEntityResolver.swift
//  ImageGallery
//
//  Resolves the sidebar selection to its current folder, tag or smart folder
//  (with orphan fallback) and exposes the scope flags used by filtering.
//  Reach it through `grid.sidebarEntities`.
//

import os
import Foundation
import SwiftUI
import SwiftData

@MainActor
struct GridSidebarEntityResolver {
    let grid: GridViewModel

    /// Folder currently selected in the sidebar, fetched by UUID and cached.
    /// Missing folders fall back to `.all` so a deleted selection cannot
    /// strand the UI.
    var currentFolder: Folder? {
        let sel = grid.dependencies.state.browsing.sidebarSelection()
        if sel == grid.sidebarEntityCache.folderSelection, let cached = grid.sidebarEntityCache.currentFolder { return cached }
        guard case .folder(let id) = sel, let modelContext = grid.dependencies.state.library.modelContext() else {
            grid.sidebarEntityCache.currentFolder = nil
            grid.sidebarEntityCache.folderSelection = sel
            return nil
        }
        let folder = modelContext.fetchFirst(Folder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback: deleted/missing folder selections return to the library root.
        if folder == nil {
            grid.dependencies.actions.navigation.recoverSidebarSelection(.all)
            // The next assignment (folder = nil) clears the cached selection.
        }
        grid.sidebarEntityCache.currentFolder = folder
        grid.sidebarEntityCache.folderSelection = sel
        return folder
    }

    /// Tag currently selected in the sidebar, fetched by UUID and cached.
    var currentTag: Tag? {
        let sel = grid.dependencies.state.browsing.sidebarSelection()
        if sel == grid.sidebarEntityCache.tagSelection, let cached = grid.sidebarEntityCache.currentTag { return cached }
        guard case .tag(let id) = sel, let modelContext = grid.dependencies.state.library.modelContext() else {
            grid.sidebarEntityCache.currentTag = nil
            grid.sidebarEntityCache.tagSelection = sel
            return nil
        }
        let tag = modelContext.fetchFirst(Tag.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if tag == nil {
            grid.dependencies.actions.navigation.recoverSidebarSelection(.all)
        }
        grid.sidebarEntityCache.currentTag = tag
        grid.sidebarEntityCache.tagSelection = sel
        return tag
    }

    /// Smart folder currently selected in the sidebar, fetched by UUID and cached.
    var currentSmartFolder: SmartFolder? {
        let sel = grid.dependencies.state.browsing.sidebarSelection()
        if sel == grid.sidebarEntityCache.smartFolderSelection, let cached = grid.sidebarEntityCache.currentSmartFolder { return cached }
        guard case .smartFolder(let id) = sel, let modelContext = grid.dependencies.state.library.modelContext() else {
            grid.sidebarEntityCache.currentSmartFolder = nil
            grid.sidebarEntityCache.smartFolderSelection = sel
            return nil
        }
        let sf = modelContext.fetchFirst(SmartFolder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if sf == nil {
            grid.dependencies.actions.navigation.recoverSidebarSelection(.all)
        }
        grid.sidebarEntityCache.currentSmartFolder = sf
        grid.sidebarEntityCache.smartFolderSelection = sel
        return sf
    }

    /// Decoded filter for the current smart folder.
    /// nil = no smart folder active; `.empty` (isActive == false) = active
    /// with no constraint, which filters nothing.
    var smartFolderFilter: FilterState? {
        currentSmartFolder?.decodedFilter
    }

    var filterUnfiled: Bool {
        if case .unfiled = grid.dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterDuplicates: Bool {
        if case .duplicates = grid.dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterRecent7Days: Bool {
        if case .recent7Days = grid.dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterLargeFiles: Bool {
        if case .largeFiles = grid.dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterInTrash: Bool {
        if case .recentlyDeleted = grid.dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }
}
