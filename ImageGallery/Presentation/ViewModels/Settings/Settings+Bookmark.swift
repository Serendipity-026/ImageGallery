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
    /// Resolves the bookmark once at startup.
    /// Does not throw on failure; only writes the importLocationResolvedPath cache.
    /// - stale: keep the cached path; the next startImport clears it.
    /// - other errors: cache nil; the UI shows "Not Set".
    func resolveImportLocationBookmarkIfNeeded() {
        guard let bookmarkData = importLocationBookmark else { return }
        do {
            let resolved = try SecurityScopedBookmark.resolve(data: bookmarkData)
            importLocationResolvedPath = resolved.url.path
            if resolved.isStale {
                Logger.app.warning("importLocationBookmark resolve isStale=true, 启动后再由 startImport 清掉")
            }
        } catch {
            Logger.app.warning(
                "importLocationBookmark 启动 resolve 失败: \(String(describing: error), privacy: .private), 缓存为 nil")
            importLocationResolvedPath = nil
        }
    }
}
