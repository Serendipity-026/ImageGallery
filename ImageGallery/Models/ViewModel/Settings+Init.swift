//
//  Settings+Init.swift
//  ImageGallery
//
//  V6.122.3: 抽 init() 从 UserDefaults 读 22 字段到独立 file
//    V5.58-1 起步: UserSettings 之前永远从硬编码默认开始, 必须 ContentView L512-523 一次性 push
//    @AppStorage → model.settings 才能拿到持久化值。V5.58-1 改为 init() 一次性读 UserDefaults,
//    UserSettings 变成 in-memory source of truth。
//    V6.12 收尾 ②: UserDefaults 实例注入 — 测试传 isolated suite 防污染
//    V6.95.2 (audit C24): bookmark init reader 优先读新 key, 缺失时尝试从 deprecated 旧 string 升级
//    0 access control 调整 — 走跨 file extension init
//
//  关联字段 (主 file):
//    - defaults: UserDefaults (L37)
//    - UserDefaultsKeys 22 keys (Config/UserDefaultsKeys.swift)
//    - SecurityScopedBookmark (V6.95.2 audit C24 migration)
//    - P3-1/P3-2 (dead field cleanup): 删 showDetail / detailColumnWidth UserDefaults 读
//

import os  // V6.169: Logger.app
import Foundation
import SwiftUI

extension UserSettings {
    // MARK: - V5.58-1: init() 从 UserDefaults 读 13 字段
    //
    // V5.52-2 漏的 init-from-UserDefaults——之前 UserSettings 永远从硬编码默认开始,
    // 必须 ContentView L512-523 一次性 push @AppStorage → model.settings 才能拿到持久化值.
    //
    // 现在 init() 一次性读 UserDefaults, UserSettings 变成 in-memory source of truth.
    // didSet 在 init 内不触发 (Swift 语义), 所以 field declaration 默认值 + init 覆盖赋值是安全的.
    //
    // scrollAnchorPhotoID 是 String? —— 空字符串当 nil 处理避免脏数据
    //
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // 12 个键值——用 object(forKey:) + 类型转换, 缺字段或类型不匹配 fallback 到 field 默认
        if let stored = defaults.string(forKey: UserDefaultsKeys.viewModeRaw) {
            self.viewModeRaw = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.showSidebar) != nil {
            self.showSidebar = defaults.bool(forKey: UserDefaultsKeys.showSidebar)
        }
        // P3-1: 删 showDetail UserDefaults 读 — 字段已删, init 0 reader
        if let stored = defaults.string(forKey: UserDefaultsKeys.accentColorID) {
            self.accentColorID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.trashRetentionDays) != nil {
            self.trashRetentionDays = defaults.integer(forKey: UserDefaultsKeys.trashRetentionDays)
        }
        if defaults.object(forKey: UserDefaultsKeys.appearanceMode) != nil {
            self.appearanceMode = defaults.integer(forKey: UserDefaultsKeys.appearanceMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSize) != nil {
            self.thumbnailSize = defaults.double(forKey: UserDefaultsKeys.thumbnailSize)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sidebarSelection) {
            self.sidebarSelection = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sortOption) {
            self.sortOption = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailLayoutMode) != nil {
            self.thumbnailLayoutMode = defaults.integer(forKey: UserDefaultsKeys.thumbnailLayoutMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.sidebarColumnWidth) != nil {
            self.sidebarColumnWidth = defaults.double(forKey: UserDefaultsKeys.sidebarColumnWidth)
        }
        // P3-2: 删 detailColumnWidth UserDefaults 读 — 字段已删
        // V5.90: 4 个导入/导出偏好
        if defaults.object(forKey: UserDefaultsKeys.autoDeduplicate) != nil {
            self.autoDeduplicate = defaults.bool(forKey: UserDefaultsKeys.autoDeduplicate)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoGenerateThumbnails) != nil {
            self.autoGenerateThumbnails = defaults.bool(forKey: UserDefaultsKeys.autoGenerateThumbnails)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultExportFormat) {
            self.defaultExportFormat = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.defaultExportQuality) != nil {
            self.defaultExportQuality = defaults.double(forKey: UserDefaultsKeys.defaultExportQuality)
        }

        // V5.55-2 scrollAnchorPhotoID: 空字符串当 nil 处理
        if let stored = defaults.string(forKey: UserDefaultsKeys.scrollAnchorPhotoID), !stored.isEmpty {
            self.scrollAnchorPhotoID = stored
        }

        // V6.12.16: language 从 UserDefaults 读——缺字段 fallback .zhHans
        if let stored = defaults.string(forKey: UserDefaultsKeys.language) {
            self.language = stored
        }
        // V6.39.0: 新增 2 字段
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultImportLocation) {
            self.defaultImportLocation = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.doubleClickAction) {
            self.doubleClickAction = stored
        }
        // V6.95.12: floatingToolbar 从 UserDefaults 读 (Bool)
        if defaults.object(forKey: UserDefaultsKeys.floatingToolbar) != nil {
            self.floatingToolbar = defaults.bool(forKey: UserDefaultsKeys.floatingToolbar)
        }
        // V6.95.2 (audit C24): bookmark 字段 init reader
        //   优先读新 key; 缺失时尝试从 deprecated 旧 string 升级:
        //   1) 旧 string 还原 URL → 2) 在沙盒下尝试用 .withSecurityScope 重新建 bookmark
        //   3) 成功就写新 key + 清旧 key; 失败就保留旧 string (没权限的旧值, 触发 toast)
        if let stored = defaults.data(forKey: UserDefaultsKeys.importLocationBookmark) {
            self.importLocationBookmark = stored
        } else if let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
                  !legacyString.isEmpty,
                  let legacyURL = URL(string: legacyString) {
            // V6.95.2: legacy 升级 — 旧 V6.39.1 存的 file:// 绝对路径
            //   沙盒下该路径大概率已失效 (container path 漂移), 但仍尝试一次:
            //   - 能 bookmark: 写新 key + 删旧 key
            //   - 不能 bookmark: 保留旧 string, ImportViewModel 会清掉并 toast
            do {
                let bookmark = try legacyURL.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                self.importLocationBookmark = bookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                Logger.app.info("V6.95.2 migration: defaultImportLocation \(legacyString, privacy: .public) → bookmark (legacy 升级成功)")
            } catch {
                // 沙盒下旧路径通常已失效; 保留旧 string, 让 ImportViewModel 在下次 startImport 时
                // 通过 fileExists 检测清掉 + toast (走原 V6.39.1 兜底路径)
                Logger.app.warning("V6.95.2 migration: legacy defaultImportLocation \(legacyString, privacy: .public) 无法升级为 bookmark: \(String(describing: error), privacy: .public)")
                // V6.139: 设标志位, ContentViewModel.checkLegacyMigrationFailed 启动时检测弹 toast
                //   init() 启动期 ContentViewModel 还没建好, 没法直接弹 toast, 用 @Observable 标志位
                legacyMigrationFailed = true
            }
        }
        // V6.45: 持久化最后选中 category (跨 app restart 记忆)
        if let stored = defaults.string(forKey: UserDefaultsKeys.lastSettingsCategory) {
            self.lastSettingsCategory = stored
        }
        // V6.58 (audit P1.1): fontScale init reader — V6.33.1 加的字段漏了 init,
        //   didSet 写得起作用但重启读不回来, 用户改字号重启后丢失
        if let stored = defaults.string(forKey: UserDefaultsKeys.fontScale) {
            self.fontScale = stored
        }
    }
}
