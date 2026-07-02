//
//  Settings.swift
//  ImageGallery
//
//  V5.52-2: 12 个 @AppStorage 镜像到 @Observable class
//  原因: @AppStorage 是 SwiftUI DynamicProperty, 不能放在非 View 类里
//  View 保留 @AppStorage 作为 source of truth (兼容外部写: ImageGalleryApp menu / SettingsView)
//  Model 通过 Binding 同步到 Settings 字段, didSet 写回 UserDefaults
//
//  V5.58-1: 加 init() 从 UserDefaults 读 13 字段——修 V5.52-2 漏的 init-from-UserDefaults
//    之前 UserSettings 永远从硬编码默认开始, 必须 ContentView L512-523 push 才能拿到持久化值
//    现在 init() 一次性从 UserDefaults 读, model 变成真正的 in-memory source of truth
//    SettingsView 子 View 改用 @Bindable UserSettings, 不再需要 @AppStorage 双写
//
//  命名: SwiftUI 自带 Settings scene (ImageGalleryApp.swift:92 用作 `Settings { SettingsView() }`),
//  所以本类改名 UserSettings, 但 ContentViewModel 里 `var settings = UserSettings()` 字段仍叫 settings (调用点短)
//
//  注意: @Observable macro 只支持 class 不支持 struct, 所以 UserSettings 是 final class
//  (而不是 @Observable struct 拷贝值语义——我们需要引用语义让 view 订阅变化)
//

import Foundation
import SwiftUI
import os  // V6.95.2 (audit C24): importLocationBookmark resolve 走 Logger.app

/// V6.95.1 (audit C22): 22 个 UserDefaults key 改走 Config/UserDefaultsKeys.swift 集中常量
/// V5.52: 13 个 UserDefaults 键的 @Observable 镜像 (V5.58-1 加 init() 从 UserDefaults 读)
/// - View 持有 @AppStorage (source of truth) → 推到 model.settings via Binding
/// - Settings 字段被改时 didSet 写回 UserDefaults (双写保持外部兼容)
/// - Future V5.52 String Catalog 时: 直接换 NSLocalizedString fallback
@MainActor
@Observable
final class UserSettings {
    // V6.12 收尾 ②: UserDefaults 实例注入——测试传 isolated suite 防污染
    //   默认 .standard (生产), 测试 `UserSettings(defaults: isolatedSuite)` 自隔离
    //   didSet 通过 self.defaults 写回, 不再硬编码 UserDefaults.standard
    private let defaults: UserDefaults


    // MARK: - 12 个 @AppStorage 镜像 (V6.169: 从 +Appearance.swift 搬回 9 视图偏好 stored property, Swift 禁止 extension stored)
    /// V3.6.13: viewMode 改用 @AppStorage 持久化 (SettingsView 可设默认)
    /// ContentView @AppStorage("viewModeRaw") = ViewMode.grid.rawValue
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }
    /// V3.6.13: 侧栏可见性 (ImageGalleryApp 菜单 ⌃⌘S 写)
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }
    /// V3.6.13: 强调色 (SettingsView AccentSettingsView 写)
    var accentColorID: String = AccentColor.system.rawValue {
        didSet { defaults.set(accentColorID, forKey: UserDefaultsKeys.accentColorID) }
    }
    /// V3.6.13: 回收站保留天数 (SettingsView LibrarySettingsView 写)
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue {
        didSet { defaults.set(trashRetentionDays, forKey: UserDefaultsKeys.trashRetentionDays) }
    }
    /// V3.6.22: 外观模式 (SettingsView AppearanceSettingsView 写)
    var appearanceMode: Int = AppearanceMode.defaultValue.rawValue {
        didSet { defaults.set(appearanceMode, forKey: UserDefaultsKeys.appearanceMode) }
    }
    /// V5.30: 240 → 200 默认 (Photos 真版密度); SettingsView slider 写
    var thumbnailSize: Double = 200 {
        didSet { defaults.set(thumbnailSize, forKey: UserDefaultsKeys.thumbnailSize) }
    }
    /// V3.6.13: 侧栏选中项 (跟 sidebarSelection @AppStorage 同步)
    var sidebarSelection: String = "all" {
        didSet { defaults.set(sidebarSelection, forKey: UserDefaultsKeys.sidebarSelection) }
    }
    /// V5.31: importedAtDesc → filenameAsc 默认
    var sortOption: String = SortOption.filenameAsc.rawValue {
        didSet { defaults.set(sortOption, forKey: UserDefaultsKeys.sortOption) }
    }
    /// V5.17: 缩略图布局模式 (方格/按比例)
    var thumbnailLayoutMode: Int = ThumbnailLayoutMode.defaultValue.rawValue {
        didSet { defaults.set(thumbnailLayoutMode, forKey: UserDefaultsKeys.thumbnailLayoutMode) }
    }
    /// 侧栏列宽持久化
    var sidebarColumnWidth: Double = 220 {
        didSet { defaults.set(sidebarColumnWidth, forKey: UserDefaultsKeys.sidebarColumnWidth) }
    }

    // MARK: - V5.90: 导入/导出偏好 (V6.169.1: 4 stored 从 +Layout.swift 搬回, Swift 禁止 extension stored)
    /// V5.90: 导入时自动去重 (跳过已存在的图片, 跟导入流程 import 钩子用)
    var autoDeduplicate: Bool = true {
        didSet { defaults.set(autoDeduplicate, forKey: UserDefaultsKeys.autoDeduplicate) }
    }
    /// V5.90: 导入时生成缩略图
    var autoGenerateThumbnails: Bool = true {
        didSet { defaults.set(autoGenerateThumbnails, forKey: UserDefaultsKeys.autoGenerateThumbnails) }
    }
    /// V5.90: 默认导出格式 (jpg/png/heic)
    var defaultExportFormat: String = ExportFormat.defaultValue.rawValue {
        didSet { defaults.set(defaultExportFormat, forKey: UserDefaultsKeys.defaultExportFormat) }
    }
    /// V5.90: 默认导出质量 (0.0-1.0)
    var defaultExportQuality: Double = 0.9 {
        didSet { defaults.set(defaultExportQuality, forKey: UserDefaultsKeys.defaultExportQuality) }
    }


    // MARK: - V6.21.0 (Phase 1.1 UX polish): 用户偏好 (V6.169.1: 8 stored 从 +Other.swift + 1 stored 从 +Bookmark.swift 搬回)
    /// V6.16 (P0 #2): 滚动锚点 photo ID — date group / smart folder 切换时保留位置
    var scrollAnchorPhotoID: String? = nil {
        didSet { defaults.set(scrollAnchorPhotoID, forKey: UserDefaultsKeys.scrollAnchorPhotoID) }
    }
    /// V6.139: 旧默认导入位置 (V6.39.1 存 file:// 绝对路径) → security-scoped bookmark 迁移失败
    ///   启动时检测, Settings.init() 写 legacyMigrationFailed=true, ContentViewModel.checkLegacyMigrationFailed 弹 toast
    ///   提示用户去 Settings 重新选择
    var legacyMigrationFailed: Bool = false {
        didSet { defaults.set(legacyMigrationFailed, forKey: UserDefaultsKeys.legacyMigrationFailed) }
    }
    /// V6.131 (P1-1): UI 语言 — SettingsView LanguagePicker 改, 走 Bundle.setLanguage() 重启生效
    var language: String = Language.zhHans.rawValue {
        didSet { defaults.set(language, forKey: UserDefaultsKeys.language) }
    }
    /// V6.33.1: 字号缩放 — 舒适/超大, 注入 Dynamic Type 全 app 字号响应
    var fontScale: String = FontScale.defaultValue.rawValue {
        didSet { defaults.set(fontScale, forKey: UserDefaultsKeys.fontScale) }
    }
    /// V6.137: SettingsView 上次打开的分类 (左侧导航) — 启动时恢复
    var lastSettingsCategory: String = SettingsCategory.general.rawValue {
        didSet { defaults.set(lastSettingsCategory, forKey: UserDefaultsKeys.lastSettingsCategory) }
    }
    /// V6.39.1: 默认导入位置 (路径字符串, 配 +Bookmark.swift 的 importLocationBookmark 用)
    ///   路径给 UI 显示, bookmark 给 security-scoped 访问
    /// V6.169.10: 补 importLocationResolvedPath 字段 (之前 V6.39.1 漏加)
    ///   bookmark 解析出来的实际路径 — 跟 defaultImportLocation 区别:
    ///   - defaultImportLocation = 用户设置的路径 (可能 .fileURL 旧格式, 启动时 resolve)
    ///   - importLocationResolvedPath = bookmark resolve 出的真实路径 (UI 显示 + 比较)
    ///   ImportViewModel.startImport L60/115/123 写入
    var importLocationResolvedPath: String? = nil {
        didSet { defaults.set(importLocationResolvedPath, forKey: UserDefaultsKeys.importLocationResolvedPath) }
    }
    var defaultImportLocation: String? = nil {
        didSet { defaults.set(defaultImportLocation, forKey: UserDefaultsKeys.defaultImportLocation) }
    }
    /// V6.110 (P1-1): 双击 cell 行为 — 沉浸式大图 / 选中 / 快速 look
    var doubleClickAction: String = DoubleClickAction.defaultValue.rawValue {
        didSet { defaults.set(doubleClickAction, forKey: UserDefaultsKeys.doubleClickAction) }
    }
    /// V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — false 系统默认, true 玻璃浮岛
    ///   V6.95.17 改 MainSplitView 用 @AppStorage 内部读 (跟 user default 双向同步)
    var floatingToolbar: Bool = false {
        didSet { defaults.set(floatingToolbar, forKey: UserDefaultsKeys.floatingToolbar) }
    }
    /// V6.39.1: 默认导入位置 security-scoped bookmark — startImport 解析拿权限
    ///   跟 defaultImportLocation (路径) 配对使用
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

    // MARK: - V6.22.3 (P2 #10): 是否显示过 onboarding 3-card sheet
    ///   V6.70: 删 — 新手引导取消, 字段不再使用
    ///   老 UserDefaults key "hasSeenOnboarding" 变 orphan (无害, 不读不写)

    // P3-2 (dead field cleanup): 删 detailColumnWidth 字段
    //   V6.95.1 (Part 6) 删主窗口 Detail 列, 字段变死代码
    //   ContentView.swift:138 注释 V6.76 删接线
    //   配合 P3-2 同步删: ContentViewModel.detailColumnWidth proxy + detailDragStartWidth
    //                    + UserDefaultsKeys.detailColumnWidth + init 读 + reset 重置

    // MARK: - V5.55-2: P0 滚动位置保留
    // 存当前 ScrollView 顶部可见 photo 的 UUID——下次启动恢复


}
