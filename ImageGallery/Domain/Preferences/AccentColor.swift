//
//  AccentColor.swift
//  ImageGallery
//
//  User-configurable app accent color options.
//
//  设计意图：
//  - 1 个 "跟随系统" + 8 个预设色 = 9 个 case
//  - rawValue 是 UserDefaults 持久化键（@AppStorage("accentColorID")），
//    绝对不能改，否则老用户设置会丢失
//  - SwiftUI Color 映射留在 UI 层 (AccentColor+Color.swift)；模型只用 Foundation
//
//  ⚠️ rawValue 和 case 顺序由 AccentColorTests 锁定为契约。
//  任何重命名/重排都必须同步修改测试。
//

import Foundation

enum AccentColor: String, CaseIterable, Identifiable {
    case system
    case blue
    case purple
    case pink
    case red
    case orange
    case yellow
    case green
    case graphite

    var id: String { rawValue }

    /// 用户可见的本地化名。
    var displayName: String {
        switch self {
        case .system:   return Copy.Models.accentColorSystem
        case .blue:     return Copy.Models.accentColorBlue
        case .purple:   return Copy.Models.accentColorPurple
        case .pink:     return Copy.Models.accentColorPink
        case .red:      return Copy.Models.accentColorRed
        case .orange:   return Copy.Models.accentColorOrange
        case .yellow:   return Copy.Models.accentColorYellow
        case .green:    return Copy.Models.accentColorGreen
        case .graphite: return Copy.Models.accentColorGraphite
        // Unknown future values fall back to the persisted default.
        @unknown default: return Copy.Models.accentColorSystem
        }
    }
}
