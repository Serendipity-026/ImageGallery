//
//  Settings+Bookmark.swift
//  ImageGallery
//
//  V6.122.1: 抽 import location bookmark 业务到独立 file
//    - importLocationBookmark: Data? — V6.95.2 (audit C24) security-scoped bookmark 持久化
//      (替代 V6.39.1 file:// 绝对路径, 沙盒化后跨 launch 失效)
//    - importLocationResolvedPath: String? — 启动时 resolve 后的友好显示路径, 不持久化
//    - resolveImportLocationBookmarkIfNeeded(): 启动时 resolve 一次, 失败不抛
//    跟 V6.119/120/121 (ContentViewModel/GridViewModel/ImportViewModel) 同范式
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file):
//    - defaults: UserDefaults (L37)
//    - UserDefaultsKeys.importLocationBookmark / deprecatedDefaultImportLocationString
//    - SecurityScopedBookmark (Utility)
//    - Logger.app
//    - 旧 defaultImportLocation: String? 字段保留 (8 处 caller 兼容), 跟 importLocationBookmark 并存
//

import Foundation
import SwiftUI
import os  // V6.95.2 (audit C24): Logger.app

extension UserSettings {
    // MARK: - V6.95.2 (audit C24): security-scoped bookmark — 默认导入位置
    //   之前 V6.39.1 defaultImportLocation 存的是 file:// 绝对路径
    //   V6.95.0 sandbox 化后跨 launch 失效 (沙盒 container 路径每次启动会变)
    //   改存 bookmarkData (URL.bookmarkData(options: .withSecurityScope, ...))
    //   启动时 resolve + startAccessingSecurityScopedResource() 才能稳定访问
    //
    //   字段关系:
    //     - importLocationBookmark: Data?  ← 真值源, 持久化 (UserDefaults)
    //     - importLocationResolvedPath: String?  ← 运行时缓存, @ObservationIgnored (不持久化)
    //                                            启动时 resolve 一次, 后续展示用
    //   旧 defaultImportLocation: String? 字段保留:
    //     - 8 处现存 call site (ImportViewModel.startImport 等) 不破坏
    //     - 启动 init() 一次性 read-then-erase 升级 (V6.95.2 migration)
    //     - SettingsView 显示优先用 resolved path, fallback 到 old string
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

    /// V6.95.2 (audit C24): 运行时 resolve 后的友好显示路径
    ///   启动时由 importLocationBookmark 解析得到; 不持久化, 每次 launch 重新 resolve
    ///   @ObservationIgnored: 这是缓存不是 source of truth, view 不需要 observe
    @ObservationIgnored var importLocationResolvedPath: String? = nil

    /// V6.95.2 (audit C24): 启动时 resolve bookmark 一次
    ///   必须在 ImageGalleryApp.init() 之后调 (UserSettings 已就位)
    ///   失败不抛 (startImport 时还有兜底); 仅写 importLocationResolvedPath 缓存
    ///   - stale: 缓存路径保留 (用户能看到原位置) + 下次 startImport 会清掉
    ///   - 其他错误: 缓存 nil, UI 显示 "未设置"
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
