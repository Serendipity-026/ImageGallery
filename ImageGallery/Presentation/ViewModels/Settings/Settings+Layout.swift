//
//  Settings+Layout.swift
//  ImageGallery
//
//  Typed layout/export wrappers for settings UI bindings.
//

import Foundation
import SwiftUI

extension UserSettings {
    /// SettingsView Picker binds directly to the ExportFormat enum.
    var appExportFormat: ExportFormat {
        get { ExportFormat(rawValue: defaultExportFormat) ?? .defaultValue }
        set { defaultExportFormat = newValue.rawValue }
    }
    /// SettingsView ExportQualitySlider binds directly to a Double (0.0-1.0).
    var appExportQuality: Double {
        get { defaultExportQuality }
        set { defaultExportQuality = newValue }
    }
}
