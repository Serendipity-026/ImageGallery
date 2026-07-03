//
//  Settings+Layout.swift
//  ImageGallery
//
//  V6.169.1: 修 Swift "Extensions must not contain stored properties" 编译错
//    之前 +Layout.swift 含 4 stored (autoDeduplicate / autoGenerateThumbnails / defaultExportFormat /
//    defaultExportQuality) — 全部错放在 extension, Swift 编译禁止
//    4 stored 全部搬回 Settings.swift 主 file
//    本 file 留 2 typed wrapper computed (appExportFormat / appExportQuality) 跟 V6.43 范式
//
//  之前 V6.122.2 / V6.122.3 抽 +Layout.swift 时估计 stored 在主 file, 后续 refactor 误搬到 extension
//

import Foundation
import SwiftUI

extension UserSettings {
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 ExportFormat enum
    var appExportFormat: ExportFormat {
        get { ExportFormat(rawValue: defaultExportFormat) ?? .defaultValue }
        set { defaultExportFormat = newValue.rawValue }
    }
    /// V6.169.1: typed wrapper — SettingsView ExportQualitySlider 直接绑 Double (0.0-1.0)
    var appExportQuality: Double {
        get { defaultExportQuality }
        set { defaultExportQuality = newValue }
    }
}
