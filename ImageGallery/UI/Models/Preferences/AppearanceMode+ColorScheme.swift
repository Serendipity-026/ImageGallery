//
//  AppearanceMode+ColorScheme.swift
//  ImageGallery
//
//  SwiftUI ColorScheme mapping for the appearance preference. The persisted
//  enum lives in Domain/Preferences so Core and Presentation can share it
//  without importing SwiftUI.
//

import SwiftUI

extension AppearanceMode {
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
}
