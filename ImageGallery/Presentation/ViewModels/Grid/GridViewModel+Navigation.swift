//
//  GridViewModel+Navigation.swift
//  ImageGallery
//
//  V6.120.4: 抽 navigation title + 派生 string + 搜索历史 5 业务到独立 file
//    - currentViewTitle: V4.2.0 P0❸ navigationTitle, V6.08 .folder/.tag UUID fetch
//    - batchDeleteTitle: V4.0.0 批量删除 dialog 标题
//    - duplicateDialogTitle: V4.0.0 重复检测 dialog title
//    - recentSearches: V6.62 搜索自动建议
//    - recordRecentSearch: V6.74.4 真正接入 (ContentView .onSubmit 触发)
//    跟 V6.120.1/2/3 (+Properties/+Sidebar/+Selection/+Visible) 同范式
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file + extension):
//    - core.sidebarSelection (ContentViewModel)
//    - currentFolder / currentTag / currentSmartFolder (GridViewModel+Sidebar.swift)
//    - selection.selectedIDs (SelectionState)
//    - core.importVM.importDuplicateCheck (ImportViewModel)
//    - Copy / Term (i18n)
//    注意: 跟 ContentViewModel+Navigation.swift 业务不冲突 — 一个是 sidebar 导航, 一个是 grid nav title
//

import Foundation
import SwiftUI

extension GridViewModel {
    // MARK: - navigation title / subtitle

    /// V4.2.0 P0❸: navigationTitle——给 Dock / ⌘⇥ / Mission Control / VoiceOver 用
    /// V6.08: .folder/.tag 改 UUID 存储, 名字从 modelContext fetch
    var currentViewTitle: String {
        switch core?.currentSidebarSelection {
        case .all, .none:           return Copy.gridViewTitleAll
        case .unfiled:              return Copy.sidebarUnfiled
        case .duplicates:           return Copy.sidebarDuplicates
        case .recent7Days:          return Copy.gridTitleRecent7Days
        case .largeFiles:           return Copy.gridTitleLargeFiles
        case .recentlyDeleted:      return Term.recycleBin
        case .albums:               return "全部相簿"
        case .tags:                 return "全部标签"
        case .folder:               return currentFolder?.name ?? Copy.gridViewTitleAll
        case .tag:                  return currentTag.map { "#\($0.name)" } ?? Copy.gridViewTitleAll
        // P4.1.1: 智能文件夹标题 — 名字来自 decoded entity, 删除时 fallback "智能文件夹"
        case .smartFolder:          return currentSmartFolder?.name ?? Copy.smartFolderFallback
        // V6.201: @unknown default 兜底 — 未来 SidebarSelection 加新 case 走 .all 标题
        @unknown default:            return Copy.gridViewTitleAll
        }
    }

    // MARK: - 派生 string

    /// V4.0.0: dialog 标题——批量删除 (复用 showingDuplicateCheck binding 模式)
    var batchDeleteTitle: String {
        let n = selection.selectedIDs.count
        return n == 0 ? Copy.deleteConfirmTitle : Copy.alertDeleteNPhotos(n)
    }

    /// V4.0.0: 重复检测 dialog title
    /// V6.28.1: importDuplicateCheck 迁 ImportViewModel — 走 core?.importVM.importDuplicateCheck
    var duplicateDialogTitle: String {
        guard let check = core?.importVM.importDuplicateCheck else { return "" }
        return Copy.duplicatesFoundBreakdown(check.existing.count, newCount: check.newCount)
    }

    /// V6.74.4: 记录最近搜索 — dedup (大小写不敏感) + trim 非空 + cap 20
    ///   触发时机: ContentView .onSubmit(of: .search) (用户回车 / 提交)
    ///   行为: 重复词移到最前 (Photos / Finder 范式), 超过 20 截断
    ///   不在 setter 自动触发: 避免用户输入 "ca" → "t" 时 rec "ca"
    func recordRecentSearch(_ query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var deduped = recentSearches.filter { $0.caseInsensitiveCompare(trimmed) != .orderedSame }
        deduped.insert(trimmed, at: 0)  // 最新在最前
        if deduped.count > 20 {
            deduped = Array(deduped.prefix(20))
        }
        recentSearches = deduped
    }
}
