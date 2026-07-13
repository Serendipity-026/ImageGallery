//
//  Settings+Appearance.swift
//  ImageGallery
//
//  Typed appearance wrappers for settings UI bindings.
//

import Foundation
import SwiftUI

extension UserSettings {
    /// SettingsView Picker 直接绑定 ViewMode enum。
    var appViewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        set { viewModeRaw = newValue.rawValue }
    }
    /// SettingsView PhotosSettingRadios 直接绑定 TrashRetentionDays enum。
    var appTrashRetentionDays: TrashRetentionDays {
        get { TrashRetentionDays(rawValue: trashRetentionDays) ?? .defaultValue }
        set { trashRetentionDays = newValue.rawValue }
    }
}
