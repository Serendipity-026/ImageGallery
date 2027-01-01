//
//  GridViewModel+Sidebar.swift
//  ImageGallery
//
//  Sidebar-derived entities and filter flags.
//

import os
import Foundation
import SwiftUI
import SwiftData

extension GridViewModel {
    /// 当前侧栏选中的 folder，按 UUID fetch 并缓存。
    /// Orphan UUID fallback: folder 缺失时自动回到 `.all`，避免 UI 卡在已删除项目。
    var currentFolder: Folder? {
        let sel = dependencies.state.browsing.sidebarSelection()
        if sel == sidebarEntityCache.folderSelection, let cached = sidebarEntityCache.currentFolder { return cached }
        guard case .folder(let id) = sel, let modelContext = dependencies.state.library.modelContext() else {
            sidebarEntityCache.currentFolder = nil
            sidebarEntityCache.folderSelection = sel
            return nil
        }
        let folder = modelContext.fetchFirst(Folder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback: deleted/missing folder selections return to the library root.
        if folder == nil {
            dependencies.actions.navigation.recoverSidebarSelection(.all)
            // 清 cached: 下一行 (folder = nil) 会重 set sidebarEntityCache.currentFolder = nil
        }
        sidebarEntityCache.currentFolder = folder
        sidebarEntityCache.folderSelection = sel
        return folder
    }

    /// 当前侧栏选中的 tag，按 UUID fetch 并缓存。
    var currentTag: Tag? {
        let sel = dependencies.state.browsing.sidebarSelection()
        if sel == sidebarEntityCache.tagSelection, let cached = sidebarEntityCache.currentTag { return cached }
        guard case .tag(let id) = sel, let modelContext = dependencies.state.library.modelContext() else {
            sidebarEntityCache.currentTag = nil
            sidebarEntityCache.tagSelection = sel
            return nil
        }
        let tag = modelContext.fetchFirst(Tag.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if tag == nil {
            dependencies.actions.navigation.recoverSidebarSelection(.all)
        }
        sidebarEntityCache.currentTag = tag
        sidebarEntityCache.tagSelection = sel
        return tag
    }

    /// 当前侧栏选中的 smartFolder，按 UUID fetch 并缓存。
    var currentSmartFolder: SmartFolder? {
        let sel = dependencies.state.browsing.sidebarSelection()
        if sel == sidebarEntityCache.smartFolderSelection, let cached = sidebarEntityCache.currentSmartFolder { return cached }
        guard case .smartFolder(let id) = sel, let modelContext = dependencies.state.library.modelContext() else {
            sidebarEntityCache.currentSmartFolder = nil
            sidebarEntityCache.smartFolderSelection = sel
            return nil
        }
        let sf = modelContext.fetchFirst(SmartFolder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if sf == nil {
            dependencies.actions.navigation.recoverSidebarSelection(.all)
        }
        sidebarEntityCache.currentSmartFolder = sf
        sidebarEntityCache.smartFolderSelection = sel
        return sf
    }

    /// 当前 smartFolder 的 filter (decoded)
    ///   nil = no smart folder active; .empty (isActive=false) = 激活但无 constraint, 走 no-op
    var smartFolderFilter: FilterState? {
        currentSmartFolder?.decodedFilter
    }

    var filterUnfiled: Bool {
        if case .unfiled = dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterDuplicates: Bool {
        if case .duplicates = dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterRecent7Days: Bool {
        if case .recent7Days = dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterLargeFiles: Bool {
        if case .largeFiles = dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }

    var filterInTrash: Bool {
        if case .recentlyDeleted = dependencies.state.browsing.sidebarSelection() { return true }
        return false
    }
}
