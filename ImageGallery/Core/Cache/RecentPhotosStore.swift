//
//  RecentPhotosStore.swift
//  ImageGallery
//
//  跟踪最近导入的照片（最多 20 个），存储到 UserDefaults。
//  File > Open Recent 菜单点击后在 Finder 中显示对应文件。
//
//  工作流：
//  - 用户导入照片 → ImageImporter 调 recordImports(_:) 添加
//  - File > Open Recent 菜单展示最近导入
//  - 点击 recent → NSWorkspace.activateFileViewerSelecting 揭示文件
//

import AppKit
import Foundation
import Observation

/// 跟踪最近导入的照片 URL（最多 20 个）
@MainActor
@Observable
final class RecentPhotosStore {
    static let shared = RecentPhotosStore()

    /// UserDefaults key
    private static let storageKey = UserDefaultsKeys.recentPhotosPaths

    /// 最多保留 20 个
    private let maxCount = 20

    var urls: [URL] = []

    private init() {
        load()
    }

    /// 记录多个 URL
    /// 只记录仍存在的 URL，避免 Open Recent 里出现已失效文件。
    func recordImports(_ newURLs: [URL]) {
        let fm = FileManager.default
        let existing = newURLs.filter { fm.fileExists(atPath: $0.path) }
        for url in existing {
            urls.removeAll { $0.path == url.path }
            urls.insert(url, at: 0)
        }
        if urls.count > maxCount {
            urls = Array(urls.prefix(maxCount))
        }
        save()
    }

    /// 清空所有
    func clear() {
        urls.removeAll()
        save()
    }

    /// 在 Finder 中揭示文件
    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    // MARK: - 持久化

    private func load() {
        let paths = AppRuntimeEnvironment.userDefaults().stringArray(forKey: Self.storageKey) ?? []
        urls = paths.compactMap { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func save() {
        let paths = urls.map { $0.path }
        AppRuntimeEnvironment.userDefaults().set(paths, forKey: Self.storageKey)
    }
}
