//
//  Settings+Bookmark.swift
//  ImageGallery
//
//  V6.169.1: 修 Swift "Extensions must not contain stored properties" 编译错
//    之前 +Bookmark.swift 含 1 stored (importLocationBookmark) — 错放在 extension
//    1 stored 搬回 Settings.swift 主 file
//    本 file 0 业务段, 保留头记录拆分史
//
//  V6.235 A.12 hotfix: 补回 resolveImportLocationBookmarkIfNeeded() 方法
//    V6.169.1 搬走 importLocationBookmark stored 时, 把同 extension 里的 method 一起误删
//    (V6.122.1 当时 method 跟 stored 在同一 extension, V6.169.1 只搬了 stored)
//    ImageGalleryApp+Body.swift L52 `$sharedSettings.resolveImportLocationBookmarkIfNeeded`
//    一直依赖此方法, 删除后编译错 (Value of type 'Binding<UserSettings>' has no dynamic member...)
//    补回 method (body 跟 V6.122.1/V6.95.2 当时一致: resolve 一次, 失败不抛, 写 importLocationResolvedPath 缓存)
//

import Foundation
import SwiftUI
import os  // V6.95.2 (audit C24): Logger.app

extension UserSettings {
    /// V6.95.2 (audit C24): 启动时 resolve bookmark 一次
    ///   必须在 ImageGalleryApp.init() 之后调 (UserSettings 已就位)
    ///   失败不抛 (startImport 时还有兜底); 仅写 importLocationResolvedPath 缓存
    ///   - stale: 缓存路径保留 (用户能看到原位置) + 下次 startImport 会清掉
    ///   - 其他错误: 缓存 nil, UI 显示 "未设置"
    /// V6.235 A.12 hotfix: V6.169.1 搬 stored 时 method 误删, 补回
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
