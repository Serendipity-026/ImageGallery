//
//  SettingsView+Types.swift
//  ImageGallery
//
//  Shared settings metrics, links, categories, and maintenance notifications.

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum SettingsMetrics {
    static let titleSubtitleGap: CGFloat = Spacing.xs
}

enum SettingsLinks {
    static let projectHomepage = "https://github.com/fighter-99/ImageGalleryXcode"
    static let helpDocs = "https://github.com/fighter-99/ImageGalleryXcode#readme"
    static let issueTracker = "https://github.com/fighter-99/ImageGalleryXcode/issues"
}

enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general       // 通用
    case library       // 图库
    case viewing       // 查看
    case advanced      // 高级维护动作。

    var id: String { rawValue }

    static func normalized(rawValue: String) -> SettingsCategory {
        switch rawValue {
        case "import":
            return .library
        case "thumbnail":
            return .viewing
        default:
            return SettingsCategory(rawValue: rawValue) ?? .general
        }
    }

    var title: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneral
        case .library:    return Copy.settingsCategoryLibrary
        case .viewing:    return Copy.settingsCategoryViewing
        case .advanced:   return Copy.settingsCategoryAdvanced
        @unknown default: return Copy.settingsCategoryGeneral
        }
    }

    /// Short description shown under the category title.
    var subtitle: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneralSubtitle
        case .library:    return Copy.settingsCategoryLibrarySubtitle
        case .viewing:    return Copy.settingsCategoryViewingSubtitle
        case .advanced:   return Copy.settingsCategoryAdvancedSubtitle
        @unknown default: return Copy.settingsCategoryGeneralSubtitle
        }
    }

    /// macOS System Settings / Photos Preferences 风格 SF Symbol；全部使用 outline icon。
    var icon: String {
        switch self {
        case .general:    return "gearshape"              // 通用 — 齿轮
        case .library:    return "photo.stack"             // 图库 — 照片堆叠
        case .viewing:    return "rectangle.grid.3x3"      // 查看 — 3x3 网格
        case .advanced:   return "wrench.and.screwdriver"  // 高级 — 扳手螺丝刀
        // 未来新增类别时保持通用图标兜底。
        @unknown default: return "gearshape"
        }
    }
}

// MARK: - Advanced maintenance events
extension Notification.Name {
    static let clearThumbnailCacheRequested = Notification.Name("settings.clearThumbnailCacheRequested")
    static let rebuildThumbnailCacheRequested = Notification.Name("settings.rebuildThumbnailCacheRequested")
    static let rebuildIndexRequested = Notification.Name("settings.rebuildIndexRequested")
}
