//
//  Settings+Appearance.swift
//  ImageGallery
//
//  V6.122.2: 抽视图偏好 8 字段 + 5 typed wrapper 到独立 file
//    - viewModeRaw / appViewMode: V3.6.13 + V6.39.0 typed wrapper
//    - showSidebar: V3.6.13 (ImageGalleryApp 菜单 ⌃⌘S 写)
//    - accentColorID: V3.6.13 (SettingsView AccentSettingsView 写)
//    - trashRetentionDays / appTrashRetentionDays: V3.6.13 + V6.43 typed wrapper
//    - appearanceMode: V3.6.22 (SettingsView AppearanceSettingsView 写)
//    - thumbnailSize: V5.30 (240 → 200 默认, SettingsView slider 写)
//    - sidebarSelection: V3.6.13 (@AppStorage 同步)
//    - sortOption: V5.31 (importedAtDesc → filenameAsc 默认)
//    - thumbnailLayoutMode: V5.17
//    - sidebarColumnWidth: 侧栏列宽持久化
//    跟 V6.122.1 (+Bookmark) 同范式 — 跨 file extension, 0 access control 调整
//    0 业务改动 — 全部 8 字段 + 5 wrapper 走同 module 可见
//
//  关联字段 (主 file):
//    - defaults: UserDefaults (L37)
//    - UserDefaultsKeys 22 keys (Config/UserDefaultsKeys.swift)
//    - ViewMode / AccentColor / TrashRetentionDays / AppearanceMode / SortOption / ThumbnailLayoutMode
//

import Foundation
import SwiftUI

extension UserSettings {
    /// V3.6.13: viewMode 改用 @AppStorage 持久化 (SettingsView 可设默认)
    /// ContentView @AppStorage("viewModeRaw") = ViewMode.grid.rawValue
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }
    /// V6.39.0: typed wrapper — SettingsView Picker 直接绑 ViewMode enum 而非 String
    var appViewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        set { viewModeRaw = newValue.rawValue }
    }

    /// V3.6.13: 侧栏可见性 (ImageGalleryApp 菜单 ⌃⌘S 写)
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }

    /// P3-1 (dead field cleanup): 删 showDetail 字段
    ///   V6.95.1 (Part 6) 删了主窗口 Detail 列 + MainSplitView / ContentView 接线 + ImageGalleryApp ⌘I/⌘⌃D 菜单
    ///   ContentView.swift:32 注释: "showDetail (Settings, V5.59-2, V6.95.1 Part 6 移除接线但 settings 字段保留)"
    ///   字段保留是 V6.95.1 删接线时漏删 — 0 reader (除自身 didSet + init 读 UserDefaults)
    ///   删: var showDetail: Bool = true {...}
    ///   删: UserDefaultsKeys.showDetail (配套)
    ///   删: init 读 UserDefaults showDetail 块
    ///   删: reset() 重置 showDetail = true
    ///   保留: 老用户 @AppStorage 已有 stored showDetail=false — 删字段后这条数据变孤儿
    ///     UserDefaults 里有这 key 但 Swift 0 读, 无副作用 (app 启动忽略)
    ///     留不留老 stored 数据由用户决定, 删字段安全 (无 crash)

    /// V3.6.13: 强调色 (SettingsView AccentSettingsView 写)
    var accentColorID: String = AccentColor.system.rawValue {
        didSet { defaults.set(accentColorID, forKey: UserDefaultsKeys.accentColorID) }
    }

    /// V3.6.13: 回收站保留天数 (SettingsView LibrarySettingsView 写)
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue {
        didSet { defaults.set(trashRetentionDays, forKey: UserDefaultsKeys.trashRetentionDays) }
    }
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 TrashRetentionDays enum
    var appTrashRetentionDays: TrashRetentionDays {
        get { TrashRetentionDays(rawValue: trashRetentionDays) ?? .defaultValue }
        set { trashRetentionDays = newValue.rawValue }
    }

    /// V3.6.22: 外观模式 (SettingsView AppearanceSettingsView 写)
    var appearanceMode: Int = AppearanceMode.defaultValue.rawValue {
        didSet { defaults.set(appearanceMode, forKey: UserDefaultsKeys.appearanceMode) }
    }

    /// V5.30: 240 → 200 默认 (Photos 真版密度); SettingsView slider 写
    var thumbnailSize: Double = 200 {
        didSet { defaults.set(thumbnailSize, forKey: UserDefaultsKeys.thumbnailSize) }
    }

    /// V3.6.13: 侧栏选中项 (跟 sidebarSelection @AppStorage 同步)
    var sidebarSelection: String = "all" {
        didSet { defaults.set(sidebarSelection, forKey: UserDefaultsKeys.sidebarSelection) }
    }

    /// V5.31: importedAtDesc → filenameAsc 默认
    var sortOption: String = SortOption.filenameAsc.rawValue {
        didSet { defaults.set(sortOption, forKey: UserDefaultsKeys.sortOption) }
    }

    /// V5.17: 缩略图布局模式 (方格/按比例)
    var thumbnailLayoutMode: Int = ThumbnailLayoutMode.defaultValue.rawValue {
        didSet { defaults.set(thumbnailLayoutMode, forKey: UserDefaultsKeys.thumbnailLayoutMode) }
    }

    /// 侧栏列宽持久化
    var sidebarColumnWidth: Double = 220 {
        didSet { defaults.set(sidebarColumnWidth, forKey: UserDefaultsKeys.sidebarColumnWidth) }
    }
}
