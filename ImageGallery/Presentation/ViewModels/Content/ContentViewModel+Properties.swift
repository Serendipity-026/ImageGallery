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
        set {
            settings.viewModeRaw = newValue.rawValue
            // Keep the thumbnail layout in sync with toolbar view mode changes.
            switch newValue {
            case .list:     self.layoutMode = .list
            case .grid:     self.layoutMode = .squareFit
            case .timeline: break  // timeline 不动 layoutMode
            @unknown default: break
            }
        }
    }

    /// App appearance preference parsed from persisted settings.
    var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: settings.appearanceMode) ?? .system
    }

    /// Accent color parsed from persisted settings.
    var accentColor: AccentColor {
        AccentColor(rawValue: settings.accentColorID) ?? .system
    }

    /// Thumbnail layout mode parsed from persisted settings.
    var layoutMode: ThumbnailLayoutMode {
        get { ThumbnailLayoutMode(rawValue: settings.thumbnailLayoutMode) ?? .defaultValue }
        set { settings.thumbnailLayoutMode = newValue.rawValue }
    }
}
