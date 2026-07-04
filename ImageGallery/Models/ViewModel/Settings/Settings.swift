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

    // MARK: - V6.299: 缩略图 layout 6 字段 (P0 大重构)
    //   替 hardcoded `let cellSpacing: CGFloat = 4` in PhotoGridView+Body.swift:176
    //   替 Radius.thumb (V6.270) — 改 settings 驱动
    //   showFilename / showFavoriteBadge 传到 cell view (V6.305 接线)
    /// 缩略图间距 (pt) — 范围 2-16, 默认 4
    var thumbnailSpacing: Double = 4 {
        didSet { defaults.set(thumbnailSpacing, forKey: UserDefaultsKeys.thumbnailSpacing) }
    }
    /// 缩略图圆角 (pt) — 范围 0-16, 默认 4
    var thumbnailCornerRadius: Double = 4 {
        didSet { defaults.set(thumbnailCornerRadius, forKey: UserDefaultsKeys.thumbnailCornerRadius) }
    }
    /// 是否显示文件名 (cell 底部 label)
    var showFilename: Bool = false {
        didSet { defaults.set(showFilename, forKey: UserDefaultsKeys.showFilename) }
    }
    /// 是否显示收藏角标 (cell 右上角心形 icon)
    var showFavoriteBadge: Bool = true {
        didSet { defaults.set(showFavoriteBadge, forKey: UserDefaultsKeys.showFavoriteBadge) }
    }
    /// 是否启用异步缩略图缓存 (V6.5+ 范式, 默认开启)
    var asyncThumbnailCache: Bool = true {
        didSet { defaults.set(asyncThumbnailCache, forKey: UserDefaultsKeys.asyncThumbnailCache) }
    }
    /// 缩略图缓存质量 — 3 档 low/medium/high
    var thumbnailCacheQuality: Int = ThumbnailCacheQuality.defaultValue.rawValue {
        didSet { defaults.set(thumbnailCacheQuality, forKey: UserDefaultsKeys.thumbnailCacheQuality) }
    }

    // MARK: - V6.299: 导入 2 字段 (P0 大重构)
    /// 导入时是否读取 EXIF — 决定 defaultTimeSource 是否生效
    var readEXIF: Bool = true {
        didSet { defaults.set(readEXIF, forKey: UserDefaultsKeys.readEXIF) }
    }
    /// 导入时默认时间来源 — 3 选项 exif/createdAt/importedAt
    var defaultTimeSource: String = DefaultTimeSource.defaultValue.rawValue {
        didSet { defaults.set(defaultTimeSource, forKey: UserDefaultsKeys.defaultTimeSource) }
    }

    // MARK: - V6.307: 图库 3 字段 (P0 大重构收口 — 替 V6.304 临时挪用)
    //   V6.304 Library 4 项中 2-4 项用 autoDeduplicate / autoGenerateThumbnails / legacyMigrationFailed
    //     当 toggle 替身, 字段语义不对
    //   V6.307 加 3 个真字段, 让 toggle 跟字段语义 1-1 对应:
    //   - copyOnImport: 导入时复制原图到 app 图库目录 (Photos 真版默认 true)
    //   - keepOriginalPath: 导入后保留原文件访问路径 (默认 false — 复制后不需要再访问原路径)
    //   - detectMissingFiles: 启动时扫描图库检测缺失文件 (默认 true — 数据完整性检查)
    /// V6.307: 导入时复制原图 — true 复制到 app 图库, false 只在数据库引用原路径
    var copyOnImport: Bool = true {
        didSet { defaults.set(copyOnImport, forKey: UserDefaultsKeys.copyOnImport) }
    }
    /// V6.307: 保留原始文件路径 — 导入后保留原文件的访问路径 (即使已复制)
    var keepOriginalPath: Bool = false {
        didSet { defaults.set(keepOriginalPath, forKey: UserDefaultsKeys.keepOriginalPath) }
    }
    /// V6.307: 检测缺失文件 — 启动时扫描图库, 标记数据库引用但磁盘不存在的文件
    var detectMissingFiles: Bool = true {
        didSet { defaults.set(detectMissingFiles, forKey: UserDefaultsKeys.detectMissingFiles) }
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


    // MARK: - V5.58-1: init() 从 UserDefaults 读 13 字段
    //
    // V5.52-2 漏的 init-from-UserDefaults——之前 UserSettings 永远从硬编码默认开始,
    // 必须 ContentView L512-523 一次性 push @AppStorage → model.settings 才能拿到持久化值.
    //
    // 现在 init() 一次性读 UserDefaults, UserSettings 变成 in-memory source of truth.
    // didSet 在 init 内不触发 (Swift 语义), 所以 field declaration 默认值 + init 覆盖赋值是安全的.
    //
    // scrollAnchorPhotoID 是 String? —— 空字符串当 nil 处理避免脏数据
    //
    // V6.169.16: 整 init 从 +Init.swift 搬回主类体内 (Swift extension 不能有 designated init,
    //   之前 V6.122.3 抽 file 时漏修, IDE 报 "Designated initializer cannot be declared in an extension")
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        // 12 个键值——用 object(forKey:) + 类型转换, 缺字段或类型不匹配 fallback 到 field 默认
        if let stored = defaults.string(forKey: UserDefaultsKeys.viewModeRaw) {
            self.viewModeRaw = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.showSidebar) != nil {
            self.showSidebar = defaults.bool(forKey: UserDefaultsKeys.showSidebar)
        }
        // P3-1: 删 showDetail UserDefaults 读 — 字段已删, init 0 reader
        if let stored = defaults.string(forKey: UserDefaultsKeys.accentColorID) {
            self.accentColorID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.trashRetentionDays) != nil {
            self.trashRetentionDays = defaults.integer(forKey: UserDefaultsKeys.trashRetentionDays)
        }
        if defaults.object(forKey: UserDefaultsKeys.appearanceMode) != nil {
            self.appearanceMode = defaults.integer(forKey: UserDefaultsKeys.appearanceMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSize) != nil {
            self.thumbnailSize = defaults.double(forKey: UserDefaultsKeys.thumbnailSize)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sidebarSelection) {
            self.sidebarSelection = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.sortOption) {
            self.sortOption = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailLayoutMode) != nil {
            self.thumbnailLayoutMode = defaults.integer(forKey: UserDefaultsKeys.thumbnailLayoutMode)
        }
        if defaults.object(forKey: UserDefaultsKeys.sidebarColumnWidth) != nil {
            self.sidebarColumnWidth = defaults.double(forKey: UserDefaultsKeys.sidebarColumnWidth)
        }
        // P3-2: 删 detailColumnWidth UserDefaults 读 — 字段已删
        // V5.90: 4 个导入/导出偏好
        if defaults.object(forKey: UserDefaultsKeys.autoDeduplicate) != nil {
            self.autoDeduplicate = defaults.bool(forKey: UserDefaultsKeys.autoDeduplicate)
        }
        if defaults.object(forKey: UserDefaultsKeys.autoGenerateThumbnails) != nil {
            self.autoGenerateThumbnails = defaults.bool(forKey: UserDefaultsKeys.autoGenerateThumbnails)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultExportFormat) {
            self.defaultExportFormat = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.defaultExportQuality) != nil {
            self.defaultExportQuality = defaults.double(forKey: UserDefaultsKeys.defaultExportQuality)
        }

        // V5.55-2 scrollAnchorPhotoID: 空字符串当 nil 处理
        if let stored = defaults.string(forKey: UserDefaultsKeys.scrollAnchorPhotoID), !stored.isEmpty {
            self.scrollAnchorPhotoID = stored
        }

        // V6.12.16: language 从 UserDefaults 读——缺字段 fallback .zhHans
        if let stored = defaults.string(forKey: UserDefaultsKeys.language) {
            self.language = stored
        }
        // V6.39.0: 新增 2 字段
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultImportLocation) {
            self.defaultImportLocation = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.doubleClickAction) {
            self.doubleClickAction = stored
        }
        // V6.95.12: floatingToolbar 从 UserDefaults 读 (Bool)
        if defaults.object(forKey: UserDefaultsKeys.floatingToolbar) != nil {
            self.floatingToolbar = defaults.bool(forKey: UserDefaultsKeys.floatingToolbar)
        }
        // V6.95.2 (audit C24): bookmark 字段 init reader
        //   优先读新 key; 缺失时尝试从 deprecated 旧 string 升级:
        //   1) 旧 string 还原 URL → 2) 在沙盒下尝试用 .withSecurityScope 重新建 bookmark
        //   3) 成功就写新 key + 清旧 key; 失败就保留旧 string (没权限的旧值, 触发 toast)
        if let stored = defaults.data(forKey: UserDefaultsKeys.importLocationBookmark) {
            self.importLocationBookmark = stored
        } else if let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
                  !legacyString.isEmpty,
                  let legacyURL = URL(string: legacyString) {
            // V6.95.2: legacy 升级 — 旧 V6.39.1 存的 file:// 绝对路径
            //   沙盒下该路径大概率已失效 (container path 漂移), 但仍尝试一次:
            //   - 能 bookmark: 写新 key + 删旧 key
            //   - 不能 bookmark: 保留旧 string, ImportViewModel 会清掉并 toast
            do {
                let bookmark = try legacyURL.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                self.importLocationBookmark = bookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                Logger.app.info("V6.95.2 migration: defaultImportLocation \(legacyString, privacy: .public) → bookmark (legacy 升级成功)")
            } catch {
                // 沙盒下旧路径通常已失效; 保留旧 string, 让 ImportViewModel 在下次 startImport 时
                // 通过 fileExists 检测清掉 + toast (走原 V6.39.1 兜底路径)
                Logger.app.warning("V6.95.2 migration: legacy defaultImportLocation \(legacyString, privacy: .public) 无法升级为 bookmark: \(String(describing: error), privacy: .public)")
                // V6.139: 设标志位, ContentViewModel.checkLegacyMigrationFailed 启动时检测弹 toast
                //   init() 启动期 ContentViewModel 还没建好, 没法直接弹 toast, 用 @Observable 标志位
                legacyMigrationFailed = true
            }
        }
        // V6.45: 持久化最后选中 category (跨 app restart 记忆)
        if let stored = defaults.string(forKey: UserDefaultsKeys.lastSettingsCategory) {
            self.lastSettingsCategory = stored
        }
        // V6.58 (audit P1.1): fontScale init reader — V6.33.1 加的字段漏了 init,
        //   didSet 写得起作用但重启读不回来, 用户改字号重启后丢失
        if let stored = defaults.string(forKey: UserDefaultsKeys.fontScale) {
            self.fontScale = stored
        }

        // V6.299: 缩略图 layout 6 字段 init reader
        if defaults.object(forKey: UserDefaultsKeys.thumbnailSpacing) != nil {
            self.thumbnailSpacing = defaults.double(forKey: UserDefaultsKeys.thumbnailSpacing)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCornerRadius) != nil {
            self.thumbnailCornerRadius = defaults.double(forKey: UserDefaultsKeys.thumbnailCornerRadius)
        }
        if defaults.object(forKey: UserDefaultsKeys.showFilename) != nil {
            self.showFilename = defaults.bool(forKey: UserDefaultsKeys.showFilename)
        }
        if defaults.object(forKey: UserDefaultsKeys.showFavoriteBadge) != nil {
            self.showFavoriteBadge = defaults.bool(forKey: UserDefaultsKeys.showFavoriteBadge)
        }
        if defaults.object(forKey: UserDefaultsKeys.asyncThumbnailCache) != nil {
            self.asyncThumbnailCache = defaults.bool(forKey: UserDefaultsKeys.asyncThumbnailCache)
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailCacheQuality) != nil {
            self.thumbnailCacheQuality = defaults.integer(forKey: UserDefaultsKeys.thumbnailCacheQuality)
        }

        // V6.299: 导入 2 字段 init reader
        if defaults.object(forKey: UserDefaultsKeys.readEXIF) != nil {
            self.readEXIF = defaults.bool(forKey: UserDefaultsKeys.readEXIF)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultTimeSource) {
            self.defaultTimeSource = stored
        }

        // V6.307: 图库 3 字段 init reader
        if defaults.object(forKey: UserDefaultsKeys.copyOnImport) != nil {
            self.copyOnImport = defaults.bool(forKey: UserDefaultsKeys.copyOnImport)
        }
        if defaults.object(forKey: UserDefaultsKeys.keepOriginalPath) != nil {
            self.keepOriginalPath = defaults.bool(forKey: UserDefaultsKeys.keepOriginalPath)
        }
        if defaults.object(forKey: UserDefaultsKeys.detectMissingFiles) != nil {
            self.detectMissingFiles = defaults.bool(forKey: UserDefaultsKeys.detectMissingFiles)
        }
    }
}
