//
//  SettingsView+Types.swift
//  ImageGallery
//
//  V6.140.1: 抽 SettingsView 3 enum + 1 ext (SettingsMetrics + SettingsLinks + SettingsCategory
//    + Notification.Name ext) → SettingsView+Types.swift
//    跟 V6.119-135 + V6.137-139 范式一致 — 跨 file 抽 type 段
//    抽 2 段 (L29-L93 + L298-L301, 共 67 行) — 类型与协议共享基础设施
//    0 业务逻辑改动, 0 调用方变化 (SettingsMetrics / SettingsLinks / SettingsCategory /
//      Notification.Name.emptyTrashRequested 等直接访问 OK)
//
//  关联字段:
//    - SettingsView 主 struct (主 file) — 用 SettingsMetrics / SettingsCategory
//    - SettingsView+Section.swift (V6.140.2 抽) — 用 SettingsMetrics (titleSubtitleGap)
//    - SettingsView+Body.swift (V6.140.3 抽) — 用 SettingsCategory switch
//    - Copy 字段 (Models/UI/Copy+Storage.swift V6.136.2 抽) — settingsCategoryXxx 文案
//    - UserSettings (Model) — settings.lastSettingsCategory 持久化
//    - ContentViewModel — 接收 .emptyTrashRequested 通知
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

// MARK: - V6.39.0: 设置类别 (7 categories, 平衡密度)
// V6.90.0: 7 → 5 categories 合并 — 回收站并入图库, 快捷键并入通用
//   跟 macOS Sonoma+ System Settings 实际 5-6 categories 接近, segmented 视觉密度减 30%
//   跳: 快捷键走 menu (KeyboardShortcutsSheet 走 Help menu), 跟 macOS 真版一致
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    case general       // 通用: 启动默认值 + 双击行为 + 高级 actions + 快捷键 (V6.90 并入)
    case appearance    // 外观: 主题/强调色/字体大小
    case library       // 图库: 导入/导出 + 回收站 (V6.90 并入)
    case language      // 语言
    case about         // 关于

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneral
        case .appearance: return Copy.settingsCategoryAppearance
        case .library:    return Copy.settingsCategoryLibrary
        case .language:   return Copy.settingsCategoryLanguage
        case .about:      return Copy.settingsCategoryAbout
        // V6.178.3: @unknown default 兜底 — 通用兜底 (跟 .general 范式一致)
        @unknown default: return Copy.settingsCategoryGeneral
        }
    }

    /// V6.41: category 简短描述 — Photos 风格 detail 顶部大标题下方 subtitle
    var subtitle: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneralSubtitle
        case .appearance: return Copy.settingsCategoryAppearanceSubtitle
        case .library:    return Copy.settingsCategoryLibrarySubtitle
        case .language:   return Copy.settingsCategoryLanguageSubtitle
        case .about:      return Copy.settingsCategoryAboutSubtitle
        // V6.178.3: @unknown default 兜底
        @unknown default: return Copy.settingsCategoryGeneralSubtitle
        }
    }

    /// V6.86.4: macOS Sonoma+ System Settings / Photos Preferences 风格 SF Symbol — sidebar 类别 icon
    ///   全部 outline (non-fill) — 视觉锤跟系统 Settings 一致
    ///   原 V6.07 沿用全部 .fill (solid), light mode 视觉重量重, 跟 System Settings 真版对比露馅
    ///   现在 outline 细线, 选中态视觉锤用 Surface.selected 背景 (不用 icon 形状变化)
    /// V6.90.0: 删 .trash / .shortcuts case (合并后无)
    var icon: String {
        switch self {
        case .general:    return "gearshape"
        case .appearance: return "paintbrush"
        case .library:    return "photo.stack"
        case .language:   return "globe"
        case .about:      return IconNames.infoCircle
        // V6.178.3: @unknown default 兜底
        @unknown default: return "gearshape"
        }
    }
}

// MARK: - V6.39.0: NotificationCenter 事件
extension Notification.Name {
    static let emptyTrashRequested = Notification.Name("settings.emptyTrashRequested")
    // V6.290 (P1 polish): 顶部菜单栏 File > Import... 项 — 通知 ContentView 触发 importVM.startImport()
    //   跟 .emptyTrashRequested 同 pattern (V6.39.0 范式)
    //   ⌘O 快捷键在 ImageGalleryApp+Body.swift CommandGroup 内绑 (跟 ⌘⇧N new folder 范式一致)
    static let importRequested = Notification.Name("menu.importRequested")
}
