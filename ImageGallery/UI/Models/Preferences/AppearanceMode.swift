//
//  AppearanceMode.swift
//  ImageGallery
//
//  App appearance mode options.
//  - .system: 跟随系统设置
//  - .light:  强制浅色
//  - .dark:   强制深色
//
//  跟 SwiftUI .preferredColorScheme() 集成：
//  - .system → 传 nil（不覆盖系统）
//  - .light / .dark → 传对应 ColorScheme
//

import SwiftUI

enum AppearanceMode: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .system: return Copy.appearanceModeSystem
        case .light: return Copy.appearanceModeLight
        case .dark: return Copy.appearanceModeDark
        // Unknown future values fall back to the persisted default.
        @unknown default: return Copy.appearanceModeSystem
        }
    }

    var icon: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        // Unknown future values use the system icon.
        @unknown default: return "circle.lefthalf.filled"
        }
    }

    /// 映射到 SwiftUI ColorScheme（.system → nil，让系统决定）
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        // Unknown future values follow the system appearance.
        @unknown default: return nil
        }
    }

    /// 持久化默认值（首次安装：跟随系统）
    static var defaultValue: AppearanceMode { .system }
}
