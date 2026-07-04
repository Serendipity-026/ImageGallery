//
//  GridViewModel+Sidebar.swift
//  ImageGallery
//
//  V6.120.2: 抽 Sidebar 派生 8 var 到独立 file
//    - currentFolder: V6.08 UUID fetch + V6.38.0 cache
//    - currentTag: 同 currentFolder 模式
//    - currentSmartFolder: P4.1.1 smartFolder UUID fetch + cache
//    - smartFolderFilter: P4.1.1 decoded filter
//    - filterUnfiled / filterDuplicates / filterRecent7Days / filterLargeFiles / filterInTrash:
//      5 个 sidebar flag 派生
//    跟 V6.120.1 (+Properties) 同范式 — 跨 file extension, 0 access control 调整
//    0 业务改动 — 全部 cached 字段跟 current var 走同 module, extension 可见
//
//  关联字段 (主 file):
//    - core.sidebarSelection (ContentViewModel, L91) — 读
//    - core.modelContext (SwiftData ModelContext) — 读
//    主 file 留 @Query 缓存 (allPhotos/folders/allTags/smartFoldersCache, L66-73) 留主 file
//    主 file 留 MARK 占位 (Sidebar 派生 flag / 选中派生)
//

import os  // V6.169: Logger.app
import Foundation
import SwiftUI
import SwiftData

extension GridViewModel {
    /// V6.08: 当前侧栏选中的 folder——从 modelContext 按 UUID fetch
    /// V6.38.0 (P0 perf): 加 cache — SidebarSelection 是 Hashable, 缓存命中避免 SwiftData fetch
    ///   之前每次访问 = 1 次 SQLite round-trip; 现在仅 sidebarSelection 真变时 fetch
    ///   invalidation: cachedSidebarSelection 跟当前 core.sidebarSelection 不等 → 重 fetch
    /// V6.175.4 (P0 真 bug): orphan UUID fallback — folder 不存在时, 之前只 cachedCurrentFolder=nil, 返 nil
    ///   用户体验: sidebarSelection 仍 = .folder(UUID), UI 卡在 .folder 视觉 (空 grid + sidebar 选中已删 folder)
    ///   修法: fetchFirst 返 nil → core.sidebarSelection = .all 兜底, 跟 V6.08 注释"失效" 对齐
    ///   走 isNavigating flag (跟 V6.96.17 goBack/goForward 同 pattern) 抑制 onChange 推 history
    ///   0 视觉回归: orphan 启动 → 自动跳 .all, 用户无感 (folder 已删, 跳 .all 是合理 fallback)
    var currentFolder: Folder? {
        let sel = core?.currentSidebarSelection
        if sel == cachedFolderSelection, let cached = cachedCurrentFolder { return cached }
        guard case .folder(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentFolder = nil
            cachedFolderSelection = sel
            return nil
        }
        // V6.68 (Q9 错误处理统一): 改用 modelContext.fetchFirst — 失败时 Logger.swiftData.error 留诊断线索
        //   之前 try? ... .first 完全静默, fetch 错误没法诊断
        let folder = modelContext.fetchFirst(Folder.self, predicate: #Predicate { $0.id == id })
        // V6.175.4: orphan UUID fallback — fetchFirst 返 nil 且 sidebarSelection 是 .folder(id) (UUID 已 insert 但 DB 找不到)
        //   即 folder 被删/迁移/损坏, 兜底改 sidebarSelection = .all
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

    /// V6.08: 当前侧栏选中的 tag——同 currentFolder 模式
    /// V6.38.0 (P0 perf): 加 cache (同 currentFolder 模式)
    /// V6.175.4: orphan UUID fallback (跟 currentFolder 同模式)
    var currentTag: Tag? {
        let sel = core?.currentSidebarSelection
        if sel == cachedTagSelection, let cached = cachedCurrentTag { return cached }
        guard case .tag(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentTag = nil
            cachedTagSelection = sel
            return nil
        }
        // V6.68 (Q9): fetchFirst 收口 (跟 currentFolder 同模式)
        let tag = modelContext.fetchFirst(Tag.self, predicate: #Predicate { $0.id == id })
        // V6.175.4: orphan UUID fallback
        if tag == nil, let core {
            core.isNavigating = true
            core.sidebarSelection = .all
            core.isNavigating = false
        }
        cachedCurrentTag = tag
        cachedTagSelection = sel
        return tag
    }

    /// P4.1.1: 当前侧栏选中的 smartFolder——跟 currentFolder/currentTag 同 UUID fetch 模式
    /// V6.38.0 (P0 perf): 加 cache (同 currentFolder 模式)
    /// V6.175.4: orphan UUID fallback (跟 currentFolder 同模式)
    var currentSmartFolder: SmartFolder? {
        let sel = core?.currentSidebarSelection
        if sel == cachedSmartFolderSelection, let cached = cachedCurrentSmartFolder { return cached }
        guard case .smartFolder(let id) = sel, let modelContext = core?.modelContext else {
            cachedCurrentSmartFolder = nil
            cachedSmartFolderSelection = sel
            return nil
        }
        // V6.68 (Q9): fetchFirst 收口
        let sf = modelContext.fetchFirst(SmartFolder.self, predicate: #Predicate { $0.id == id })
        // V6.175.4: orphan UUID fallback
        if sf == nil, let core {
            core.isNavigating = true
            core.sidebarSelection = .all
            core.isNavigating = false
        }
        cachedCurrentSmartFolder = sf
        cachedSmartFolderSelection = sel
        return sf
    }

    /// P4.1.1: 当前 smartFolder 的 filter (decoded)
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
