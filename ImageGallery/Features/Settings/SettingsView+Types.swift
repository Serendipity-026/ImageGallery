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

// MARK: - V6.39.0 + V6.300: 设置类别 (5 categories, 跟功能 1-1 映射)
// V6.90.0: 7 → 5 categories 合并 — 回收站并入图库, 快捷键并入通用
// V6.300 (P0 大重构): 重命名 5 case — 跟 macOS Photos Preferences + 用户最新要求一致
//   旧: general / appearance / library / language / about (杂项分类, 跟功能不挂钩)
//   新: general / library / \`import\` / thumbnail / advanced (跟功能 1-1, 视觉密度统一)
//   删 4 个旧 case: appearance / language / about / accessibility 都不在用户要求的 5 分类中
//   跳: 快捷键走 menu (KeyboardShortcutsSheet 走 Help menu), 跟 macOS 真版一致
enum SettingsCategory: String, CaseIterable, Identifiable, Hashable {
    // V6.300 (P0 大重构): 5 categories 重命名 — 跟 macOS Photos 真版 + 用户最新要求一致
    //   旧: general / appearance / library / language / about (5 杂项, 跟功能不直接挂钩)
    //   新: general / library / \`import\` / thumbnail / advanced (跟功能 1-1 映射, 5 个 tab 视觉密度统一)
    //   - general: 启动默认值 + 双击行为 + 重置 (3 row 精简)
    //   - library: 图库保存位置/复制原图/保留路径/检测缺失 (4 row, 跟原 5 拆细)
    //   - \`import\`: EXIF/缩略图/去重/时间来源 (4 row, 新分类, 跟 import 流程配对)
    //   - thumbnail: 模式/行高/间距/圆角/文件名/角标/异步/质量 (8 row, 重点实现, 跟 macOS Photos Preferences 风格一致)
    //   - advanced: 清缓存/重建缩略图/重建索引/打开日志 (4 row, 维护 actions)
    // V6.300: \`import\` 是 Swift 关键字, enum case 必须 backtick (跟 V6.122 enum 范式)
    case general       // 通用
    case library       // 图库
    case `import`      // 导入 (backtick 关键字转义)
    case thumbnail     // 缩略图 (V6.300 重点)
    case advanced      // 高级 (V6.300 维护 actions)

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:    return Copy.settingsCategoryGeneral
        case .library:    return Copy.settingsCategoryLibrary
        case .`import`:     return Copy.settingsCategoryImport
        case .thumbnail:  return Copy.settingsCategoryThumbnail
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
        case .`import`:     return Copy.settingsCategoryImportSubtitle
        case .thumbnail:  return Copy.settingsCategoryThumbnailSubtitle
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
        case .`import`:     return "square.and.arrow.down"   // 导入 — 下载箭头
        case .thumbnail:  return "rectangle.grid.3x3"      // 缩略图 — 3x3 网格
        case .advanced:   return "wrench.and.screwdriver"  // 高级 — 扳手螺丝刀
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

    // V6.303 (P0 大重构 — Settings 高级分类 4 action): 3 个新通知
    //   走 Notification 模式 (跟 V6.39.0 .emptyTrashRequested 同 pattern)
    //   ContentViewModel 监听后执行对应操作 — 不需要 SettingsView 持有 view model
    static let clearThumbnailCacheRequested = Notification.Name("settings.clearThumbnailCacheRequested")
    static let rebuildThumbnailCacheRequested = Notification.Name("settings.rebuildThumbnailCacheRequested")
    static let rebuildIndexRequested = Notification.Name("settings.rebuildIndexRequested")
}
