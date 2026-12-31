//
//  AppearanceMode.swift
//  ImageGallery
//
//  App appearance mode options.
//  - .system: 跟随系统设置
//  - .light:  强制浅色
//  - .dark:   强制深色
//
//  SwiftUI ColorScheme 与 AppKit NSAppearance 的映射留在 UI/App 层
//  （AppearanceMode+ColorScheme.swift、AppAppearanceBridge.swift），
//  模型本身不 import SwiftUI。
//

import Foundation

enum AppearanceMode: Int, CaseIterable, Identifiable {
    case system = 0
    case light = 1
    case dark = 2

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .system: return Copy.Models.appearanceModeSystem
        case .light: return Copy.Models.appearanceModeLight
        case .dark: return Copy.Models.appearanceModeDark
        // Unknown future values fall back to the persisted default.
        @unknown default: return Copy.Models.appearanceModeSystem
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

    /// 持久化默认值（首次安装：跟随系统）
    static var defaultValue: AppearanceMode { .system }
}
