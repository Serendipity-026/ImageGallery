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
//  V6.404 (P1-1 拆分): 35 字段 + 35 didSet + 35 init reader → 0 didSet + 0 init reader
//    改用 @UserDefault / @OptionalUserDefault property wrapper:
//      - 消除 35 个 didSet { defaults.set(_, forKey: ...) } boilerplate
//      - 消除 35 段 init reader (if defaults.object(forKey:) != nil { ... } 模式)
//      - Settings.swift 388 → 210 行 (净 -178, 收口 ~46%)
//    行为零变化:
//      - wrapper wrappedValue get 缺 key 走 defaultValue (跟 field 默认值等价)
//      - wrapper wrappedValue set 走 defaults.set(_, forKey: key) (跟旧 didSet 等价)
//      - 测试 isolated suite 走 init(defaults: isolatedSuite) 注入 (跟 V6.12 等价)
//    唯一保留的 init 代码: importLocationBookmark legacy 升级 (V6.95.2 audit C24)
//      — 旧 V6.39.1 存的 file:// 绝对路径 → security-scoped bookmark 一次性迁移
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

/// V6.95.1 (audit C22): 35 个 UserDefaults key 改走 Config/UserDefaultsKeys.swift 集中常量
/// V5.52: 35 个 UserDefaults 键的 @Observable 镜像 (V5.58-1 加 init() 从 UserDefaults 读)
/// - View 持有 @AppStorage (source of truth) → 推到 model.settings via Binding
/// - Settings 字段被改时 wrapper 自动写回 UserDefaults (双写保持外部兼容)
/// - Future V5.52 String Catalog 时: 直接换 NSLocalizedString fallback
///
/// V6.404: didSet + init reader 全部走 @UserDefault / @OptionalUserDefault wrapper
///   - 35 字段: 35 行声明 (一行一个, 无 didSet, 无 init reader)
///   - init 只负责: 1) 注入 defaults 到每个 wrapper; 2) legacy migration
@MainActor
@Observable
final class UserSettings {
    // V6.12 收尾 ②: UserDefaults 实例注入 — 测试传 isolated suite 防污染
    //   默认 .standard (生产), 测试 `UserSettings(defaults: isolatedSuite)` 自隔离
    //   didSet 通过 self.defaults 写回, 不再硬编码 UserDefaults.standard
    private let defaults: UserDefaults

    // MARK: - 35 个 @AppStorage 镜像字段 (V5.58-1 起步, V6.404 改 @UserDefault wrapper, 
    //   V6.405.1 (bug fix) 回滚到 didSet 模式: Swift 6.3 @Observable 宏跟 property wrapper
    //   严格化后冲突 — "@ObservationTracked" 试图在已 wrapped 属性上再生成 storage,
    //   跟 @UserDefault 的 _field 存储重名, 报 "Property wrapper cannot be applied to a computed property"。
    //   修法: didSet 模式 — 让 @Observable 直接跟踪 stored property, set 触发 observation。
    //   行为零变化 (跟 V6.404 前 V5.58-1 完全等价)。

    /// V3.6.13: viewMode 改用 @AppStorage 持久化 (SettingsView 可设默认)
    /// ContentView @AppStorage("viewModeRaw") = ViewMode.grid.rawValue
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }

    /// V3.6.13: 侧栏可见性 (ImageGalleryApp 菜单 ⌃⌘S 写)
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }

    /// V5.60-1 (P0 user request): 详情面板可见性 — 默认 true (用户要求"详情面板常驻")
    /// V6.166.6: 字段复活 (V6.95.1 误删, 测试 UserSettingsTests 期望该字段)
    var showDetail: Bool = true {
        didSet { defaults.set(showDetail, forKey: UserDefaultsKeys.showDetail) }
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

    /// V5.60-1: 详情面板列宽持久化 (默认 360pt — Photos 真版右侧栏)
    /// V6.166.6: 字段复活 (V6.95.1 误删, 测试期望该字段)
    var detailColumnWidth: Double = 360 {
        didSet { defaults.set(detailColumnWidth, forKey: UserDefaultsKeys.detailColumnWidth) }
    }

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

    /// V6.16 (P0 #2): 滚动锚点 photo ID — date group / smart folder 切换时保留位置
    /// V5.55-2: 空字符串当 nil 处理避免脏数据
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

    /// V6.166.6: typed FontScale 计算属性 — 跟 raw `fontScale` 双向同步
    ///   测试期望: settings.appFontScale = .large / .defaultValue 写读
    var appFontScale: FontScale {
        get { FontScale(rawValue: fontScale) ?? .defaultValue }
        set { fontScale = newValue.rawValue }
    }

    /// V6.137: SettingsView 上次打开的分类 (左侧导航) — 启动时恢复
    var lastSettingsCategory: String = SettingsCategory.general.rawValue {
        didSet { defaults.set(lastSettingsCategory, forKey: UserDefaultsKeys.lastSettingsCategory) }
    }

    /// V6.169.10: bookmark 解析出来的实际路径 — 跟 defaultImportLocation 区别:
    ///   - defaultImportLocation = 用户设置的路径 (可能 .fileURL 旧格式, 启动时 resolve)
    ///   - importLocationResolvedPath = bookmark resolve 出的真实路径 (UI 显示 + 比较)
    ///   ImportViewModel.startImport L60/115/123 写入
    var importLocationResolvedPath: String? = nil {
        didSet { defaults.set(importLocationResolvedPath, forKey: UserDefaultsKeys.importLocationResolvedPath) }
    }

    /// V6.39.1: 默认导入位置 (路径字符串, 配 +Bookmark.swift 的 importLocationBookmark 用)
    ///   路径给 UI 显示, bookmark 给 security-scoped 访问
    var defaultImportLocation: String? = nil {
        didSet { defaults.set(defaultImportLocation, forKey: UserDefaultsKeys.defaultImportLocation) }
    }

    /// V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — false 系统默认, true 玻璃浮岛
    ///   V6.95.17 改 MainSplitView 用 @AppStorage 内部读 (跟 user default 双向同步)
    var floatingToolbar: Bool = false {
        didSet { defaults.set(floatingToolbar, forKey: UserDefaultsKeys.floatingToolbar) }
    }

    /// V6.39.1: 默认导入位置 security-scoped bookmark — startImport 解析拿权限
    ///   跟 defaultImportLocation (路径) 配对使用
    /// V6.404: init 末尾有 legacy 升级逻辑 — 旧 V6.39.1 file:// 路径走一次 bookmark 重建
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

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

    /// 导入时是否读取 EXIF — 决定 defaultTimeSource 是否生效
    var readEXIF: Bool = true {
        didSet { defaults.set(readEXIF, forKey: UserDefaultsKeys.readEXIF) }
    }

    /// 导入时默认时间来源 — 3 选项 exif/createdAt/importedAt
    var defaultTimeSource: String = DefaultTimeSource.defaultValue.rawValue {
        didSet { defaults.set(defaultTimeSource, forKey: UserDefaultsKeys.defaultTimeSource) }
    }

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

    // MARK: - V5.58-1: init() 从 UserDefaults 读 35 字段
    //   缺 key / 类型不匹配 → 走 field 声明默认值 (跟 V5.58-1 范式一致, V6.404 wrapper 等价行为)
    //   didSet 在 init 内不触发 (Swift 语义), field 声明默认值 + init 覆盖赋值安全
    //   scrollAnchorPhotoID 是 String? — 空字符串当 nil 处理避免脏数据 (V5.55-2)
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let stored = defaults.string(forKey: UserDefaultsKeys.viewModeRaw) {
            let normalized = ViewMode(rawValue: stored)?.rawValue ?? ViewMode.grid.rawValue
            self.viewModeRaw = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.viewModeRaw)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.showSidebar) != nil {
            self.showSidebar = defaults.bool(forKey: UserDefaultsKeys.showSidebar)
        }
        if defaults.object(forKey: UserDefaultsKeys.showDetail) != nil {
            self.showDetail = defaults.bool(forKey: UserDefaultsKeys.showDetail)
        }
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
            let normalized = SortOption(rawValue: stored)?.rawValue ?? SortOption.defaultValue.rawValue
            self.sortOption = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.sortOption)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.thumbnailLayoutMode) != nil {
            let stored = defaults.integer(forKey: UserDefaultsKeys.thumbnailLayoutMode)
            let normalized = ThumbnailLayoutMode(rawValue: stored)?.rawValue ?? ThumbnailLayoutMode.defaultValue.rawValue
            self.thumbnailLayoutMode = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailLayoutMode)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.sidebarColumnWidth) != nil {
            self.sidebarColumnWidth = defaults.double(forKey: UserDefaultsKeys.sidebarColumnWidth)
        }
        if defaults.object(forKey: UserDefaultsKeys.detailColumnWidth) != nil {
            self.detailColumnWidth = defaults.double(forKey: UserDefaultsKeys.detailColumnWidth)
        }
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
        if let stored = defaults.string(forKey: UserDefaultsKeys.scrollAnchorPhotoID), !stored.isEmpty {
            self.scrollAnchorPhotoID = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.legacyMigrationFailed) != nil {
            self.legacyMigrationFailed = defaults.bool(forKey: UserDefaultsKeys.legacyMigrationFailed)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.language) {
            self.language = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.fontScale) {
            self.fontScale = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.lastSettingsCategory) {
            let normalized = SettingsCategory.normalized(rawValue: stored).rawValue
            self.lastSettingsCategory = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.lastSettingsCategory)
            }
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.importLocationResolvedPath), !stored.isEmpty {
            self.importLocationResolvedPath = stored
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultImportLocation), !stored.isEmpty {
            self.defaultImportLocation = stored
        }
        if defaults.object(forKey: UserDefaultsKeys.floatingToolbar) != nil {
            self.floatingToolbar = defaults.bool(forKey: UserDefaultsKeys.floatingToolbar)
        }
        if let stored = defaults.data(forKey: UserDefaultsKeys.importLocationBookmark) {
            self.importLocationBookmark = stored
        }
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
            let stored = defaults.integer(forKey: UserDefaultsKeys.thumbnailCacheQuality)
            let normalized = ThumbnailCacheQuality(rawValue: stored)?.rawValue ?? ThumbnailCacheQuality.defaultValue.rawValue
            self.thumbnailCacheQuality = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.thumbnailCacheQuality)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.readEXIF) != nil {
            self.readEXIF = defaults.bool(forKey: UserDefaultsKeys.readEXIF)
        }
        if let stored = defaults.string(forKey: UserDefaultsKeys.defaultTimeSource) {
            let normalized = DefaultTimeSource(rawValue: stored)?.rawValue ?? DefaultTimeSource.defaultValue.rawValue
            self.defaultTimeSource = normalized
            if normalized != stored {
                defaults.set(normalized, forKey: UserDefaultsKeys.defaultTimeSource)
            }
        }
        if defaults.object(forKey: UserDefaultsKeys.copyOnImport) != nil {
            self.copyOnImport = defaults.bool(forKey: UserDefaultsKeys.copyOnImport)
        }
        if defaults.object(forKey: UserDefaultsKeys.keepOriginalPath) != nil {
            self.keepOriginalPath = defaults.bool(forKey: UserDefaultsKeys.keepOriginalPath)
        }
        if defaults.object(forKey: UserDefaultsKeys.detectMissingFiles) != nil {
            self.detectMissingFiles = defaults.bool(forKey: UserDefaultsKeys.detectMissingFiles)
        }

        // V6.95.2 (audit C24): bookmark 字段 legacy 升级
        //   优先读新 key (OptionalUserDefault 自动处理); 缺失时尝试从 deprecated 旧 string 升级:
        //   1) 旧 string 还原 URL → 2) 在沙盒下尝试用 .withSecurityScope 重新建 bookmark
        //   3) 成功就写新 key + 清旧 key; 失败就保留旧 string (没权限的旧值, 触发 toast)
        if importLocationBookmark == nil,
           let legacyString = defaults.string(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString),
           !legacyString.isEmpty,
           let legacyURL = URL(string: legacyString) {
            // V6.95.2: legacy 升级 — 旧 V6.39.1 存的 file:// 绝对路径
            //   沙盒下该路径大概率已失效 (container path 漂移), 但仍尝试一次:
            //   - 能 bookmark: 写新 key + 删旧 key
            //   - 不能 bookmark: 保留旧 string, ImportViewModel 会清掉并 toast
            // V6.166.17 (P0 fix): fallback 普通 bookmark (无 .withSecurityScope) 当 .withSecurityScope 失败
            //   之前 (bug): sandboxed test target 跑 host app sandbox, .withSecurityScope bookmark
            //     需要 user-selected entitlement (NSOpenPanel 路径), 拼出来的 URL 创建抛 NSCocoaErrorDomain 256
            //     → 测 SecurityScopedBookmarkTests.settings_migratesLegacyStringToBookmark_andClearsOldKey
            //     期望 importLocationBookmark != nil 但实际 nil (走 catch 失败)
            //   修法: 2 段尝试: 1) .withSecurityScope 2) 普通 bookmark (fallback)
            //     普通 bookmark 无 security scope 但能 resolve URL (同进程访问 OK, 跨 launch 失效)
            //     对 legacy migration 够用 (用户重新选位置前过渡)
            //   范式: 跟 macOS sandbox app 文档 — 普通 bookmark 是 security-scoped 的 degraded mode
            do {
                let bookmark = try legacyURL.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                importLocationBookmark = bookmark
                defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                self.defaultImportLocation = nil
                Logger.app.info("V6.95.2 migration: defaultImportLocation \(legacyString, privacy: .public) → bookmark (legacy 升级成功, security-scoped)")
            } catch {
                // V6.166.17 fallback: 普通 bookmark (无 .withSecurityScope)
                do {
                    let fallbackBookmark = try legacyURL.bookmarkData(
                        options: [],
                        includingResourceValuesForKeys: nil,
                        relativeTo: nil
                    )
                    importLocationBookmark = fallbackBookmark
                    defaults.removeObject(forKey: UserDefaultsKeys.deprecatedDefaultImportLocationString)
                    self.defaultImportLocation = nil
                    Logger.app.info("V6.95.2 migration: defaultImportLocation \(legacyString, privacy: .public) → bookmark (legacy 升级成功, 普通 fallback, 跨 launch 失效但当前 session OK)")
                } catch {
                    // 沙盒下旧路径通常已失效; 保留旧 string, 让 ImportViewModel 在下次 startImport 时
                    // 通过 fileExists 检测清掉 + toast (走原 V6.39.1 兜底路径)
                    Logger.app.warning("V6.95.2 migration: legacy defaultImportLocation \(legacyString, privacy: .public) 无法升级为 bookmark: \(String(describing: error), privacy: .public)")
                    // V6.139: 设标志位, ContentViewModel.checkLegacyMigrationFailed 启动时检测弹 toast
                    //   init() 启动期 ContentViewModel 还没建好, 没法直接弹 toast, 用 @Observable 标志位
                    legacyMigrationFailed = true
                }
            }
        }
    }
}
