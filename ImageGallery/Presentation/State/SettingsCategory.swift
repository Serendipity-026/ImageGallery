//
//  SettingsCategory.swift
//  ImageGallery
//
//  Settings page identity and navigation metadata owned by presentation state.
//

import Foundation

enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general       // 通用
    case library       // 图库
    case viewing       // 查看
    case intelligence
    case browser       // 浏览器

    var id: String { rawValue }

    static func normalized(rawValue: String) -> SettingsCategory {
        switch rawValue {
        case "import", "advanced":
            return .library
        case "thumbnail":
            return .viewing
        default:
            return SettingsCategory(rawValue: rawValue) ?? .general
        }
    }

    var title: String {
        switch self {
        case .general:    return Copy.Settings.settingsCategoryGeneral
        case .library:    return Copy.Import.settingsCategoryLibrary
        case .viewing:    return Copy.Settings.settingsCategoryViewing
        case .intelligence: return Copy.AI.aiTitle
        case .browser:    return Copy.Import.settingsCategoryBrowser
        @unknown default: return Copy.Settings.settingsCategoryGeneral
        }
    }

    /// Short description shown under the category title.
    var subtitle: String {
        switch self {
        case .general:    return Copy.Import.settingsCategoryGeneralSubtitle
        case .library:    return Copy.Import.settingsCategoryLibrarySubtitle
        case .viewing:    return Copy.Settings.settingsCategoryViewingSubtitle
        case .intelligence: return Copy.AI.aiPrivacy
        case .browser:    return Copy.Import.settingsCategoryBrowserSubtitle
        @unknown default: return Copy.Import.settingsCategoryGeneralSubtitle
        }
    }

    /// macOS System Settings / Photos Preferences 风格 SF Symbol；全部使用 outline icon。
    var icon: String {
        switch self {
        case .general:    return "gearshape"              // 通用 — 齿轮
        case .library:    return "photo.stack"             // 图库 — 照片堆叠
        case .viewing:    return "rectangle.grid.3x3"      // 查看 — 3x3 网格
        case .intelligence: return "sparkles"
        case .browser:    return "globe"                   // 浏览器 — 地球
        // 未来新增类别时保持通用图标兜底。
        @unknown default: return "gearshape"
        }
    }
}
