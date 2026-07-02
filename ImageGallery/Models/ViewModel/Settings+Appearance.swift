//
//  Settings+Appearance.swift
//  ImageGallery
//
//  V6.169: 修 Swift "Extensions must not contain stored properties" 编译错
//    之前 +Appearance.swift 含 10 stored property (viewModeRaw / showSidebar / accentColorID /
//    trashRetentionDays / appearanceMode / thumbnailSize / sidebarSelection / sortOption /
//    thumbnailLayoutMode / sidebarColumnWidth) — 全部错放在 extension, Swift 编译禁止
//    10 stored 全部搬回 Settings.swift 主 file (跨 file extension 不能含 stored)
//    本 file 留 2 typed wrapper computed (appViewMode / appTrashRetentionDays) 跟 V6.39.0 范式
//
//  之前 V6.122.2 抽 8 字段 + 5 typed wrapper 到本 file, 当时 Swift 5.x 允许 extension stored? — 不, Swift 一直禁止
//  估计 V6.122.2 当时 stored 实际在主 file, 后续 refactor 误搬到 extension
//

import Foundation
import SwiftUI

extension UserSettings {
    /// V6.39.0: typed wrapper — SettingsView Picker 直接绑 ViewMode enum 而非 String
    var appViewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        set { viewModeRaw = newValue.rawValue }
    }
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 TrashRetentionDays enum
    var appTrashRetentionDays: TrashRetentionDays {
        get { TrashRetentionDays(rawValue: trashRetentionDays) ?? .defaultValue }
        set { trashRetentionDays = newValue.rawValue }
    }
}
