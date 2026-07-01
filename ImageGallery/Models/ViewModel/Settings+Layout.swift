//
//  Settings+Layout.swift
//  ImageGallery
//
//  V6.122.2: 抽导入/导出偏好 4 字段 + 1 typed wrapper 到独立 file
//    - autoDeduplicate: V5.90 导入时自动去重 (跳过已存在的图片, 跟导入流程 import 钩子用)
//    - autoGenerateThumbnails: V5.90 导入时生成缩略图
//    - defaultExportFormat / appExportFormat: V5.90 + V6.43 typed wrapper
//    - defaultExportQuality: V5.90 (0.5..1.0)
//    跟 V6.122.1 (+Bookmark) + V6.122.2 (+Appearance) 同范式
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file):
//    - defaults: UserDefaults (L37)
//    - UserDefaultsKeys.autoDeduplicate / autoGenerateThumbnails / defaultExportFormat / defaultExportQuality
//    - ExportFormat (Model)
//

import Foundation
import SwiftUI

extension UserSettings {
    /// V5.90: 导入时自动去重 (跳过已存在的图片, 跟导入流程 import 钩子用)
    var autoDeduplicate: Bool = true {
        didSet { defaults.set(autoDeduplicate, forKey: UserDefaultsKeys.autoDeduplicate) }
    }

    /// V5.90: 导入时生成缩略图
    var autoGenerateThumbnails: Bool = true {
        didSet { defaults.set(autoGenerateThumbnails, forKey: UserDefaultsKeys.autoGenerateThumbnails) }
    }

    /// V5.90: 默认导出格式 (jpg/png/heic)
    var defaultExportFormat: String = ExportFormat.defaultValue.rawValue {
        didSet { defaults.set(defaultExportFormat, forKey: UserDefaultsKeys.defaultExportFormat) }
    }
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 ExportFormat enum
    var appExportFormat: ExportFormat {
        get { ExportFormat(rawValue: defaultExportFormat) ?? .defaultValue }
        set { defaultExportFormat = newValue.rawValue }
    }

    /// V5.90: 默认导出质量 (0.5..1.0)
    var defaultExportQuality: Double = 0.9 {
        didSet { defaults.set(defaultExportQuality, forKey: UserDefaultsKeys.defaultExportQuality) }
    }
}
