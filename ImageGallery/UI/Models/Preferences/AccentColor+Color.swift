//
//  AccentColor+Color.swift
//  ImageGallery
//
//  SwiftUI Color mapping for the accent colour preference. The persisted enum
//  lives in Domain/Preferences; the NSColor-to-Color conversion belongs to the
//  UI layer.
//

import SwiftUI
import AppKit

extension AccentColor {
    /// SwiftUI Color。.system 跟随系统设置；其余用 NSColor 系统色（自动适配明暗自适应）
    var color: Color {
        let nsColor: NSColor
        switch self {
        case .system:   return Color.accentColor
        case .blue:     nsColor = .systemBlue
        case .purple:   nsColor = .systemPurple
        case .pink:     nsColor = .systemPink
        case .red:      nsColor = .systemRed
        case .orange:   nsColor = .systemOrange
        case .yellow:   nsColor = .systemYellow
        case .green:    nsColor = .systemGreen
        case .graphite: nsColor = .systemGray
        // Unknown future values use a concrete system color.
        @unknown default: nsColor = .systemBlue
        }
        return Color(nsColor)
    }
}
