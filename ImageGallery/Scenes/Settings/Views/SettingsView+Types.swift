//
//  SettingsView+Types.swift
//  ImageGallery
//
//  V6.140.1: 抽 SettingsView 共享类型与高级维护 notification names
//    跟 V6.119-135 + V6.137-139 范式一致 — 跨 file 抽 type 段
//    抽 2 段 (L29-L93 + L298-L301, 共 67 行) — 类型与协议共享基础设施
//    0 业务逻辑改动, 0 调用方变化 (SettingsMetrics / SettingsLinks / SettingsCategory /
//
//  关联字段:
//    - SettingsView 主 struct (主 file) — 用 SettingsMetrics / SettingsCategory
//    - SettingsView+Section.swift (V6.140.2 抽) — 用 SettingsMetrics (titleSubtitleGap)
//    - SettingsView+Body.swift (V6.140.3 抽) — 用 SettingsCategory switch
//    - Copy 字段 (Models/UI/Copy+Storage.swift V6.136.2 抽) — settingsCategoryXxx 文案
//    - UserSettings (Model) — settings.lastSettingsCategory 持久化
//

import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

//   4pt 让 title 跟 subtitle 视觉"一体" (sub-header 风格), 跟真版一致
//   V6.95.52 P3-17: 删 labelColumnWidth 死代码 (V6.01 引入, V6.92.4 简化后未用)
enum SettingsMetrics {
    static let titleSubtitleGap: CGFloat = Spacing.xs
}

// MARK: - V6.39.0 + V6.64.2: 关于页面链接 (占位 → 真实 GitHub URL)
// V6.64.2: 改 internal — 测试 Wave1A11yCrashTests 锁定 URL 防回退到 placeholder
enum SettingsLinks {
    // V6.64.2: 从占位 "github.com/" 改为 fighter-99/ImageGalleryXcode 真项目 URL
    //   跟 git remote origin 一致. 即使项目还没正式发布, 链接打开也是有效仓库 (404 之前是 better than placeholder)
    static let projectHomepage = "https://github.com/fighter-99/ImageGalleryXcode"
    static let helpDocs = "https://github.com/fighter-99/ImageGalleryXcode#readme"
    static let issueTracker = "https://github.com/fighter-99/ImageGalleryXcode/issues"
}

// MARK: - 设置类别
// V6.318: 5 → 4 categories — import 并入 library, thumbnail 归入 viewing。
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general       // 通用
    case library       // 图库
    case viewing       // 查看
    case advanced      // 高级 (V6.300 维护 actions)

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
        // V6.178.3: @unknown default 兜底 — 通用兜底 (跟 .general 范式一致)
        @unknown default: return Copy.settingsCategoryGeneral
        }
    }

    /// V6.41: category 简短描述 — Photos 风格 detail 顶部大标题下方 subtitle
    /// V6.300: 5 case subtitle 全部对应更新
    var subtitle: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneralSubtitle
        case .library:    return Copy.settingsCategoryLibrarySubtitle
        case .viewing:    return Copy.settingsCategoryViewingSubtitle
        case .advanced:   return Copy.settingsCategoryAdvancedSubtitle
        // V6.178.3: @unknown default 兜底
        @unknown default: return Copy.settingsCategoryGeneralSubtitle
        }
    }

    /// V6.86.4: macOS Sonoma+ System Settings / Photos Preferences 风格 SF Symbol — sidebar 类别 icon
    ///   全部 outline (non-fill) — 视觉锤跟系统 Settings 一致
    /// V6.300: 5 case icon 全部更新 — 跟新功能分类对应
    var icon: String {
        switch self {
        case .general:    return "gearshape"              // 通用 — 齿轮
        case .library:    return "photo.stack"             // 图库 — 照片堆叠
        case .viewing:    return "rectangle.grid.3x3"      // 查看 — 3x3 网格
        case .advanced:   return "wrench.and.screwdriver"  // 高级 — 扳手螺丝刀
        // V6.178.3: @unknown default 兜底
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
