//
//  Settings+Bookmark.swift
//  ImageGallery
//
//  Security-scoped bookmark resolution for the default import location.
//

import Foundation
import SwiftUI
import os

extension UserSettings {
    /// 启动时 resolve bookmark 一次。
    /// 失败不抛；仅写 importLocationResolvedPath 缓存。
    /// - stale: 缓存路径保留，下次 startImport 清理。
    /// - 其他错误: 缓存 nil，UI 显示 "未设置"。
    func resolveImportLocationBookmarkIfNeeded() {
        guard let bookmarkData = importLocationBookmark else { return }
        do {
            let resolved = try SecurityScopedBookmark.resolve(data: bookmarkData)
            importLocationResolvedPath = resolved.url.path
            if resolved.isStale {
                Logger.app.warning("V6.95.2: importLocationBookmark resolve isStale=true, 启动后再由 startImport 清掉")
            }
        } catch {
            Logger.app.warning("V6.95.2: importLocationBookmark 启动 resolve 失败: \(String(describing: error), privacy: .public), 缓存为 nil")
            importLocationResolvedPath = nil
        }
    }
}
