//
//  ContentViewModel+Properties.swift
//  ImageGallery
//
//  Settings-backed convenience wrappers for presentation preferences.
//

import Foundation
import SwiftUI

extension ContentViewModel {
    /// View mode parsed from persisted settings.
    var viewMode: ViewMode {
        get { ViewMode(rawValue: settings.viewModeRaw) ?? .grid }
        set { settings.viewModeRaw = newValue.rawValue }
    }

    /// App appearance preference parsed from persisted settings.
    var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: settings.appearanceMode) ?? .system
    }

    /// Accent color parsed from persisted settings.
    var accentColor: AccentColor {
        AccentColor(rawValue: settings.accentColorID) ?? .system
    }
}
