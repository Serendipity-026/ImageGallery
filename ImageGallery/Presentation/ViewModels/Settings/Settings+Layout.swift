//
//  Settings+Layout.swift
//  ImageGallery
//
//  Typed layout/export wrappers for settings UI bindings.
//

import Foundation
import SwiftUI

extension UserSettings {
    /// SettingsView PhotosSettingRadios 直接绑定 ExportFormat enum。
    var appExportFormat: ExportFormat {
        get { ExportFormat(rawValue: defaultExportFormat) ?? .defaultValue }
        set { defaultExportFormat = newValue.rawValue }
    }
    /// SettingsView ExportQualitySlider 直接绑定 Double (0.0-1.0)。
    var appExportQuality: Double {
        get { defaultExportQuality }
        set { defaultExportQuality = newValue }
    }
}
