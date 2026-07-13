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
        let sel = core?.currentSidebarSelection
        if sel == cachedFolderSelection, let cached = cachedCurrentFolder { return cached }
        guard case .folder(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentFolder = nil
            cachedFolderSelection = sel
            return nil
        }
        let folder = modelContext.fetchFirst(Folder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback: deleted/missing folder selections return to the library root.
        if folder == nil, let core {
            core.isNavigating = true
            core.sidebarSelection = .all
            core.isNavigating = false
            // 清 cached: 下一行 (folder = nil) 会重 set cachedCurrentFolder = nil
        }
        cachedCurrentFolder = folder
        cachedFolderSelection = sel
        return folder
    }

    /// 当前侧栏选中的 tag，按 UUID fetch 并缓存。
    var currentTag: Tag? {
        let sel = core?.currentSidebarSelection
        if sel == cachedTagSelection, let cached = cachedCurrentTag { return cached }
        guard case .tag(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentTag = nil
            cachedTagSelection = sel
            return nil
        }
        let tag = modelContext.fetchFirst(Tag.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if tag == nil, let core {
            core.isNavigating = true
            core.sidebarSelection = .all
            core.isNavigating = false
        }
        cachedCurrentTag = tag
        cachedTagSelection = sel
        return tag
    }

    /// 当前侧栏选中的 smartFolder，按 UUID fetch 并缓存。
    var currentSmartFolder: SmartFolder? {
        let sel = core?.currentSidebarSelection
        if sel == cachedSmartFolderSelection, let cached = cachedCurrentSmartFolder { return cached }
        guard case .smartFolder(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentSmartFolder = nil
            cachedSmartFolderSelection = sel
            return nil
        }
        let sf = modelContext.fetchFirst(SmartFolder.self, predicate: #Predicate { $0.id == id })
        // Orphan UUID fallback.
        if sf == nil, let core {
            core.isNavigating = true
            core.sidebarSelection = .all
            core.isNavigating = false
        }
        cachedCurrentSmartFolder = sf
        cachedSmartFolderSelection = sel
        return sf
    }

    /// 当前 smartFolder 的 filter (decoded)
    ///   nil = no smart folder active; .empty (isActive=false) = 激活但无 constraint, 走 no-op
    var smartFolderFilter: FilterState? {
        currentSmartFolder?.decodedFilter
    }

    var filterUnfiled: Bool {
        if case .unfiled = core?.currentSidebarSelection { return true }
        return false
    }

    var filterDuplicates: Bool {
        if case .duplicates = core?.currentSidebarSelection { return true }
        return false
    }

    var filterRecent7Days: Bool {
        if case .recent7Days = core?.currentSidebarSelection { return true }
        return false
    }

    var filterLargeFiles: Bool {
        if case .largeFiles = core?.currentSidebarSelection { return true }
        return false
    }

    var filterInTrash: Bool {
        if case .recentlyDeleted = core?.currentSidebarSelection { return true }
        return false
    }
}
