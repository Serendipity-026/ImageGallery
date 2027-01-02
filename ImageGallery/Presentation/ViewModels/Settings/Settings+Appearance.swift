//
//  Settings+Appearance.swift
//  ImageGallery
//
//  Typed appearance wrappers for settings UI bindings.
//

import Foundation
import SwiftUI

enum AppLanguageActivationPolicy {
    static func launchLanguage(from settings: UserSettings) -> Language {
        settings.appLanguage
    }
}

extension UserSettings {
    var appLanguage: Language {
        get { Language(rawValue: language) ?? .zhHans }
        set {
            language = newValue.rawValue
            // Bundle localization is selected before SwiftUI scenes are built.
            // Persist the requested language for a consistent next launch;
            // the current process deliberately stays in its launch language.
            if !AppRuntimeEnvironment.isTesting() {
                UserDefaults.standard.set([newValue.localeId], forKey: "AppleLanguages")
            }
        }
    }

    var appAppearanceMode: AppearanceMode {
        get { AppearanceMode(rawValue: appearanceMode) ?? .defaultValue }
        set { appearanceMode = newValue.rawValue }
    }

    var appAccentColor: AccentColor {
        get { AccentColor(rawValue: accentColorID) ?? .system }
        set { accentColorID = newValue.rawValue }
    }

    /// SettingsView Picker binds directly to the ViewMode enum.
    var appViewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        set { viewModeRaw = newValue.rawValue }
    }
    /// SettingsView Picker binds directly to the TrashRetentionDays enum.
    var appTrashRetentionDays: TrashRetentionDays {
        get { TrashRetentionDays(rawValue: trashRetentionDays) ?? .defaultValue }
        set { trashRetentionDays = newValue.rawValue }
    }

    var viewerFilmstripDensity: FilmstripDensity {
        get { FilmstripDensity(rawValue: viewerFilmstripDensityRaw) ?? .defaultValue }
        set { viewerFilmstripDensityRaw = newValue.rawValue }
    }

    var slideshowInterval: SlideshowInterval {
        get { SlideshowInterval(rawValue: slideshowIntervalRaw) ?? .defaultValue }
        set { slideshowIntervalRaw = newValue.rawValue }
    }
}
