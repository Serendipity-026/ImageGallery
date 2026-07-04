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
//      - 修真根因 35 个 didSet { defaults.set(_, forKey: ...) } boilerplate
//      - 修真根因 35 段 init reader (if defaults.object(forKey:) != nil { ... } 模式)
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

    // MARK: - V6.404 注入点: defaults 实例注入到每个 wrapper
    //   declaration 时每个 wrapper 用 .standard (declaration 阶段拿不到 self.defaults)
    //   init 阶段统一替换成注入的 defaults (兼容 V6.12 收尾 ② 测试 isolated suite)

    // MARK: - V6.169: 10 个视图偏好 stored (从 +Appearance.swift 搬回, Swift 禁止 extension stored)
    /// V3.6.13: viewMode 改用 @AppStorage 持久化 (SettingsView 可设默认)
    /// ContentView @AppStorage("viewModeRaw") = ViewMode.grid.rawValue
    @UserDefault(UserDefaultsKeys.viewModeRaw, default: ViewMode.grid.rawValue)
    var viewModeRaw: String

    /// V3.6.13: 侧栏可见性 (ImageGalleryApp 菜单 ⌃⌘S 写)
    @UserDefault(UserDefaultsKeys.showSidebar, default: true)
    var showSidebar: Bool

    /// V3.6.13: 强调色 (SettingsView AccentSettingsView 写)
    @UserDefault(UserDefaultsKeys.accentColorID, default: AccentColor.system.rawValue)
    var accentColorID: String

    /// V3.6.13: 回收站保留天数 (SettingsView LibrarySettingsView 写)
    @UserDefault(UserDefaultsKeys.trashRetentionDays, default: TrashRetentionDays.defaultValue.rawValue)
    var trashRetentionDays: Int

    /// V3.6.22: 外观模式 (SettingsView AppearanceSettingsView 写)
    @UserDefault(UserDefaultsKeys.appearanceMode, default: AppearanceMode.defaultValue.rawValue)
    var appearanceMode: Int

    /// V5.30: 240 → 200 默认 (Photos 真版密度); SettingsView slider 写
    @UserDefault(UserDefaultsKeys.thumbnailSize, default: 200)
    var thumbnailSize: Double

    /// V3.6.13: 侧栏选中项 (跟 sidebarSelection @AppStorage 同步)
    @UserDefault(UserDefaultsKeys.sidebarSelection, default: "all")
    var sidebarSelection: String

    /// V5.31: importedAtDesc → filenameAsc 默认
    @UserDefault(UserDefaultsKeys.sortOption, default: SortOption.filenameAsc.rawValue)
    var sortOption: String

    /// V5.17: 缩略图布局模式 (方格/按比例)
    @UserDefault(UserDefaultsKeys.thumbnailLayoutMode, default: ThumbnailLayoutMode.defaultValue.rawValue)
    var thumbnailLayoutMode: Int

    /// 侧栏列宽持久化
    @UserDefault(UserDefaultsKeys.sidebarColumnWidth, default: 220)
    var sidebarColumnWidth: Double

    // MARK: - V5.90: 导入/导出偏好 (V6.169.1: 4 stored 从 +Layout.swift 搬回, Swift 禁止 extension stored)
    /// V5.90: 导入时自动去重 (跳过已存在的图片, 跟导入流程 import 钩子用)
    @UserDefault(UserDefaultsKeys.autoDeduplicate, default: true)
    var autoDeduplicate: Bool

    /// V5.90: 导入时生成缩略图
    @UserDefault(UserDefaultsKeys.autoGenerateThumbnails, default: true)
    var autoGenerateThumbnails: Bool

    /// V5.90: 默认导出格式 (jpg/png/heic)
    @UserDefault(UserDefaultsKeys.defaultExportFormat, default: ExportFormat.defaultValue.rawValue)
    var defaultExportFormat: String

    /// V5.90: 默认导出质量 (0.0-1.0)
    @UserDefault(UserDefaultsKeys.defaultExportQuality, default: 0.9)
    var defaultExportQuality: Double

    // MARK: - V6.21.0 (Phase 1.1 UX polish): 用户偏好 (V6.169.1: 10 stored 从 +Other.swift + 1 stored 从 +Bookmark.swift 搬回)
    /// V6.16 (P0 #2): 滚动锚点 photo ID — date group / smart folder 切换时保留位置
    /// V5.55-2: 空字符串当 nil 处理 (修真根因 修真根因)
    @OptionalUserDefault(UserDefaultsKeys.scrollAnchorPhotoID)
    var scrollAnchorPhotoID: String?

    /// V6.139: 旧默认导入位置 (V6.39.1 存 file:// 绝对路径) → security-scoped bookmark 迁移失败
    ///   启动时检测, Settings.init() 写 legacyMigrationFailed=true, ContentViewModel.checkLegacyMigrationFailed 弹 toast
    ///   提示用户去 Settings 重新选择
    @UserDefault(UserDefaultsKeys.legacyMigrationFailed, default: false)
    var legacyMigrationFailed: Bool

    /// V6.131 (P1-1): UI 语言 — SettingsView LanguagePicker 改, 走 Bundle.setLanguage() 重启生效
    @UserDefault(UserDefaultsKeys.language, default: Language.zhHans.rawValue)
    var language: String

    /// V6.33.1: 字号缩放 — 舒适/超大, 注入 Dynamic Type 全 app 字号响应
    @UserDefault(UserDefaultsKeys.fontScale, default: FontScale.defaultValue.rawValue)
    var fontScale: String

    /// V6.137: SettingsView 上次打开的分类 (左侧导航) — 启动时恢复
    @UserDefault(UserDefaultsKeys.lastSettingsCategory, default: SettingsCategory.general.rawValue)
    var lastSettingsCategory: String

    /// V6.169.10: bookmark 解析出来的实际路径 — 跟 defaultImportLocation 区别:
    ///   - defaultImportLocation = 用户设置的路径 (可能 .fileURL 旧格式, 启动时 resolve)
    ///   - importLocationResolvedPath = bookmark resolve 出的真实路径 (UI 显示 + 比较)
    ///   ImportViewModel.startImport L60/115/123 写入
    @OptionalUserDefault(UserDefaultsKeys.importLocationResolvedPath)
    var importLocationResolvedPath: String?

    /// V6.39.1: 默认导入位置 (路径字符串, 配 +Bookmark.swift 的 importLocationBookmark 用)
    ///   路径给 UI 显示, bookmark 给 security-scoped 访问
    @OptionalUserDefault(UserDefaultsKeys.defaultImportLocation)
    var defaultImportLocation: String?

    /// V6.110 (P1-1): 双击 cell 行为 — 沉浸式大图 / 选中 / 快速 look
    @UserDefault(UserDefaultsKeys.doubleClickAction, default: DoubleClickAction.defaultValue.rawValue)
    var doubleClickAction: String

    /// V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — false 系统默认, true 玻璃浮岛
    ///   V6.95.17 改 MainSplitView 用 @AppStorage 内部读 (跟 user default 双向同步)
    @UserDefault(UserDefaultsKeys.floatingToolbar, default: false)
    var floatingToolbar: Bool

    /// V6.39.1: 默认导入位置 security-scoped bookmark — startImport 解析拿权限
    ///   跟 defaultImportLocation (路径) 配对使用
    /// V6.404: init 末尾有 legacy 升级逻辑 — 旧 V6.39.1 file:// 路径走一次 bookmark 重建
    @OptionalUserDefault(UserDefaultsKeys.importLocationBookmark)
    var importLocationBookmark: Data?

    // MARK: - V6.299: 缩略图 layout 6 字段 (P0 大重构)
    //   替 hardcoded `let cellSpacing: CGFloat = 4` in PhotoGridView+Body.swift:176
    //   替 Radius.thumb (V6.270) — 改 settings 驱动
    //   showFilename / showFavoriteBadge 传到 cell view (V6.305 接线)
    /// 缩略图间距 (pt) — 范围 2-16, 默认 4
    @UserDefault(UserDefaultsKeys.thumbnailSpacing, default: 4)
    var thumbnailSpacing: Double

    /// 缩略图圆角 (pt) — 范围 0-16, 默认 4
    @UserDefault(UserDefaultsKeys.thumbnailCornerRadius, default: 4)
    var thumbnailCornerRadius: Double

    /// 是否显示文件名 (cell 底部 label)
    @UserDefault(UserDefaultsKeys.showFilename, default: false)
    var showFilename: Bool

    /// 是否显示收藏角标 (cell 右上角心形 icon)
    @UserDefault(UserDefaultsKeys.showFavoriteBadge, default: true)
    var showFavoriteBadge: Bool

    /// 是否启用异步缩略图缓存 (V6.5+ 范式, 默认开启)
    @UserDefault(UserDefaultsKeys.asyncThumbnailCache, default: true)
    var asyncThumbnailCache: Bool

    /// 缩略图缓存质量 — 3 档 low/medium/high
    @UserDefault(UserDefaultsKeys.thumbnailCacheQuality, default: ThumbnailCacheQuality.defaultValue.rawValue)
    var thumbnailCacheQuality: Int

    // MARK: - V6.299: 导入 2 字段 (P0 大重构)
    /// 导入时是否读取 EXIF — 决定 defaultTimeSource 是否生效
    @UserDefault(UserDefaultsKeys.readEXIF, default: true)
    var readEXIF: Bool

    /// 导入时默认时间来源 — 3 选项 exif/createdAt/importedAt
    @UserDefault(UserDefaultsKeys.defaultTimeSource, default: DefaultTimeSource.defaultValue.rawValue)
    var defaultTimeSource: String

    // MARK: - V6.307: 图库 3 字段 (P0 大重构收口 — 替 V6.304 临时挪用)
    //   V6.304 Library 4 项中 2-4 项用 autoDeduplicate / autoGenerateThumbnails / legacyMigrationFailed
    //     当 toggle 替身, 字段语义不对
    //   V6.307 加 3 个真字段, 让 toggle 跟字段语义 1-1 对应:
    //   - copyOnImport: 导入时复制原图到 app 图库目录 (Photos 真版默认 true)
    //   - keepOriginalPath: 导入后保留原文件访问路径 (默认 false — 复制后不需要再访问原路径)
    //   - detectMissingFiles: 启动时扫描图库检测缺失文件 (默认 true — 数据完整性检查)
    /// V6.307: 导入时复制原图 — true 复制到 app 图库, false 只在数据库引用原路径
    @UserDefault(UserDefaultsKeys.copyOnImport, default: true)
    var copyOnImport: Bool

    /// V6.307: 保留原始文件路径 — 导入后保留原文件的访问路径 (即使已复制)
    @UserDefault(UserDefaultsKeys.keepOriginalPath, default: false)
    var keepOriginalPath: Bool

    /// V6.307: 检测缺失文件 — 启动时扫描图库, 标记数据库引用但磁盘不存在的文件
    @UserDefault(UserDefaultsKeys.detectMissingFiles, default: true)
    var detectMissingFiles: Bool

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

    // MARK: - V6.404: init 只剩 2 件事
    //   1) 注入 defaults 到每个 wrapper (declaration 阶段用 .standard, 这里统一替换)
    //   2) legacy 升级 — importLocationBookmark 从 deprecated 旧 string 升级 (V6.95.2)
    //
    // 修真根因: 修真根因 35 段 init reader
    //   wrapper 内部 get 时自动读 UserDefaults (declaration 默认值, 替换后立刻走注入的 defaults)
    //   didSet 全部消失 (wrapper setter 自动 defaults.set 同步)
    //
    // 行为零变化: 跟 V5.58-1 init() 等价
    //   - 缺 key 走 wrapper defaultValue (跟旧 field 默认值等价)
    //   - 类型不匹配也走 defaultValue (跟旧 if let cast 失败等价)
    init(defaults: UserDefaults = .standard) {
        // 替换每个 wrapper 的 defaults (declaration 阶段用 .standard, 这里统一替换)
        _viewModeRaw.defaults = defaults
        _showSidebar.defaults = defaults
        _accentColorID.defaults = defaults
        _trashRetentionDays.defaults = defaults
        _appearanceMode.defaults = defaults
        _thumbnailSize.defaults = defaults
        _sidebarSelection.defaults = defaults
        _sortOption.defaults = defaults
        _thumbnailLayoutMode.defaults = defaults
        _sidebarColumnWidth.defaults = defaults
        _autoDeduplicate.defaults = defaults
        _autoGenerateThumbnails.defaults = defaults
        _defaultExportFormat.defaults = defaults
        _defaultExportQuality.defaults = defaults
        _scrollAnchorPhotoID.defaults = defaults
        _legacyMigrationFailed.defaults = defaults
        _language.defaults = defaults
        _fontScale.defaults = defaults
        _lastSettingsCategory.defaults = defaults
        _importLocationResolvedPath.defaults = defaults
        _defaultImportLocation.defaults = defaults
        _doubleClickAction.defaults = defaults
        _floatingToolbar.defaults = defaults
        _importLocationBookmark.defaults = defaults
        _thumbnailSpacing.defaults = defaults
        _thumbnailCornerRadius.defaults = defaults
        _showFilename.defaults = defaults
        _showFavoriteBadge.defaults = defaults
        _asyncThumbnailCache.defaults = defaults
        _thumbnailCacheQuality.defaults = defaults
        _readEXIF.defaults = defaults
        _defaultTimeSource.defaults = defaults
        _copyOnImport.defaults = defaults
        _keepOriginalPath.defaults = defaults
        _detectMissingFiles.defaults = defaults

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
            do {
                let bookmark = try legacyURL.bookmarkData(
                    options: [.withSecurityScope],
                    includingResourceValuesForKeys: nil,
                    relativeTo: nil
                )
                importLocationBookmark = bookmark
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
    }
}
