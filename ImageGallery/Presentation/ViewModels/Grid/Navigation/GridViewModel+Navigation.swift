//
//  GridViewModel+Navigation.swift
//  ImageGallery
//
//  Grid navigation title, dialog titles, and recent search history.
//

import Foundation
import SwiftUI

extension GridViewModel {
    // MARK: - navigation title / subtitle

    /// Navigation title used by the window, accessibility, and current view chrome.
    var currentViewTitle: String {
        switch dependencies.state.browsing.sidebarSelection() {
        case .diskFolder(let id, let path): return path.last ?? DiskFolders.shared.root(id)?.name ?? Copy.Library.diskFolderFallback
        case .all, .none:           return Copy.Library.gridViewTitleAll
        case .unfiled:              return Copy.Navigation.sidebarUnfiled
        case .duplicates:           return Copy.Navigation.sidebarDuplicates
        case .media(let kind):      return kind.sidebarTitle
        case .recent7Days:          return Copy.Library.gridTitleRecent7Days
        case .largeFiles:           return Copy.Library.gridTitleLargeFiles
        case .recentlyDeleted:      return Term.recycleBin
        case .albums:               return Copy.Batch.allAlbumsTitle
        case .tags:                 return Copy.Batch.allTagsTitle
        case .folder:               return currentFolder?.name ?? Copy.Library.gridViewTitleAll
        case .tag:                  return currentTag.map { "#\($0.name)" } ?? Copy.Library.gridViewTitleAll
        // Smart-folder title comes from the decoded entity; deleted folders use a fallback.
        case .smartFolder:          return currentSmartFolder?.name ?? Copy.Navigation.smartFolderFallback
        @unknown default:            return Copy.Library.gridViewTitleAll
        }
    }

    // MARK: - 派生 string

    /// Dialog title for batch deletion.
    var batchDeleteTitle: String {
        let n = selection.isEmpty ? 0 : selectedPhotosInVisible.count
        return n == 0 ? Copy.Navigation.deleteConfirmTitle : Copy.Library.alertDeleteNPhotos(n)
    }

    /// 重复检测 dialog title。
    var duplicateDialogTitle: String {
        guard let check = dependencies.state.importSession.duplicateCheck() else { return "" }
        return Copy.Library.duplicatesFoundBreakdown(check.existing.count, newCount: check.newCount)
    }

    /// 记录最近搜索 — dedup (大小写不敏感) + trim 非空 + cap 20。
    ///   触发时机: ContentView .onSubmit(of: .search) (用户回车 / 提交)
    ///   行为: 重复词移到最前, 超过 20 截断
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
