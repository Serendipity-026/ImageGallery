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

    // MARK: - V6.95.2 (audit C24): security-scoped bookmark — 默认导入位置
    //   之前 V6.39.1 defaultImportLocation 存的是 file:// 绝对路径
    //   V6.95.0 sandbox 化后跨 launch 失效 (沙盒 container 路径每次启动会变)
    //   改存 bookmarkData (URL.bookmarkData(options: .withSecurityScope, ...))
    //   启动时 resolve + startAccessingSecurityScopedResource() 才能稳定访问
    //
    //   字段关系:
    //     - importLocationBookmark: Data?  ← 真值源, 持久化 (UserDefaults)
    //     - importLocationResolvedPath: String?  ← 运行时缓存, @ObservationIgnored (不持久化)
    //                                            启动时 resolve 一次, 后续展示用
    //   旧 defaultImportLocation: String? 字段保留:
    //     - 8 处现存 call site (ImportViewModel.startImport 等) 不破坏
    //     - 启动 init() 一次性 read-then-erase 升级 (V6.95.2 migration)
    //     - SettingsView 显示优先用 resolved path, fallback 到 old string
    var importLocationBookmark: Data? = nil {
        didSet { defaults.set(importLocationBookmark, forKey: UserDefaultsKeys.importLocationBookmark) }
    }

    /// V6.95.2 (audit C24): 运行时 resolve 后的友好显示路径
    ///   启动时由 importLocationBookmark 解析得到; 不持久化, 每次 launch 重新 resolve
    ///   @ObservationIgnored: 这是缓存不是 source of truth, view 不需要 observe
    @ObservationIgnored var importLocationResolvedPath: String? = nil

    /// V6.95.2 (audit C24): 启动时 resolve bookmark 一次
    ///   必须在 ImageGalleryApp.init() 之后调 (UserSettings 已就位)
    ///   失败不抛 (startImport 时还有兜底); 仅写 importLocationResolvedPath 缓存
    ///   - stale: 缓存路径保留 (用户能看到原位置) + 下次 startImport 会清掉
    ///   - 其他错误: 缓存 nil, UI 显示 "未设置"
    func resolveImportLocationBookmarkIfNeeded() {
        guard let bookmarkData = importLocationBookmark else { return }
        do {
            let resolved = try SecurityScopedBookmark.resolve(data: bookmarkData)
            importLocationResolvedPath = resolved.url.path
            if resolved.isStale {
                Logger.app.warning("V6.95.2: importLocationBookmark resolve isStale=true, 启动后再由 startImport 清掉")
            }
        } catch {
            Logger.app.warning("V6.95.2: importLocationBookmark 启动 resolve 失败: \(String(describing: error), privacy: .public), 缓存为 nil")
            importLocationResolvedPath = nil
        }
    }

    // MARK: - 12 个 @AppStorage 镜像 (key 跟 ContentView 对齐, 防止脱节)

    /// V3.6.13: viewMode 改用 @AppStorage 持久化 (SettingsView 可设默认)
    /// ContentView @AppStorage("viewModeRaw") = ViewMode.grid.rawValue
    var viewModeRaw: String = ViewMode.grid.rawValue {
        didSet { defaults.set(viewModeRaw, forKey: UserDefaultsKeys.viewModeRaw) }
    }
    /// V6.39.0: typed wrapper — SettingsView Picker 直接绑 ViewMode enum 而非 String
    var appViewMode: ViewMode {
        get { ViewMode(rawValue: viewModeRaw) ?? .grid }
        set { viewModeRaw = newValue.rawValue }
    }

    /// V3.6.13: 侧栏可见性 (ImageGalleryApp 菜单 ⌃⌘S 写)
    var showSidebar: Bool = true {
        didSet { defaults.set(showSidebar, forKey: UserDefaultsKeys.showSidebar) }
    }

    /// P3-1 (dead field cleanup): 删 showDetail 字段
    ///   V6.95.1 (Part 6) 删了主窗口 Detail 列 + MainSplitView / ContentView 接线 + ImageGalleryApp ⌘I/⌘⌃D 菜单
    ///   ContentView.swift:32 注释: "showDetail (Settings, V5.59-2, V6.95.1 Part 6 移除接线但 settings 字段保留)"
    ///   字段保留是 V6.95.1 删接线时漏删 — 0 reader (除自身 didSet + init 读 UserDefaults)
    ///   删: var showDetail: Bool = true {...}
    ///   删: UserDefaultsKeys.showDetail (配套)
    ///   删: init 读 UserDefaults showDetail 块
    ///   删: reset() 重置 showDetail = true
    ///   保留: 老用户 @AppStorage 已有 stored showDetail=false — 删字段后这条数据变孤儿
    ///     UserDefaults 里有这 key 但 Swift 0 读, 无副作用 (app 启动忽略)
    ///     留不留老 stored 数据由用户决定, 删字段安全 (无 crash)

    /// V3.6.13: 强调色 (SettingsView AccentSettingsView 写)
    var accentColorID: String = AccentColor.system.rawValue {
        didSet { defaults.set(accentColorID, forKey: UserDefaultsKeys.accentColorID) }
    }

    /// V3.6.13: 回收站保留天数 (SettingsView LibrarySettingsView 写)
    var trashRetentionDays: Int = TrashRetentionDays.defaultValue.rawValue {
        didSet { defaults.set(trashRetentionDays, forKey: UserDefaultsKeys.trashRetentionDays) }
    }
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 TrashRetentionDays enum
    var appTrashRetentionDays: TrashRetentionDays {
        get { TrashRetentionDays(rawValue: trashRetentionDays) ?? .defaultValue }
        set { trashRetentionDays = newValue.rawValue }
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

    // MARK: - V5.90: 导入/导出偏好 (平衡 LibrarySettingsView IA)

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
    /// V6.43: typed wrapper — SettingsView PhotosSettingRadios 直接绑 ExportFormat enum
    var appExportFormat: ExportFormat {
        get { ExportFormat(rawValue: defaultExportFormat) ?? .defaultValue }
        set { defaultExportFormat = newValue.rawValue }
    }

    /// V5.90: 默认导出质量 (0.5..1.0)
    var defaultExportQuality: Double = 0.9 {
        didSet { defaults.set(defaultExportQuality, forKey: UserDefaultsKeys.defaultExportQuality) }
    }

    // MARK: - V6.21.0 (Phase 1.1 UX polish): 用户偏好 — 是否显示过 marquee hint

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
    // macOS Photos.app 标准行为:重新打开图库后保留滚动位置
    var scrollAnchorPhotoID: String? = nil {
        didSet { defaults.set(scrollAnchorPhotoID, forKey: UserDefaultsKeys.scrollAnchorPhotoID) }
    }

    /// V6.139: 旧 defaultImportLocation → bookmark 迁移失败标志
    ///   init() 启动期设 true, ContentViewModel.checkLegacyMigrationFailed 读 + 弹 toast + 重置 false
    ///   @Observable 字段, 跟 V6.95.0 类似
    ///   不持久化 (每次启动重新检测, 1 次性 toast)
    var legacyMigrationFailed: Bool = false

    // MARK: - V6.12.16: App 语言选项 (简体中文 / 繁體中文 / English)
    //   ImageGalleryApp 读 settings.language 调 .environment(\.locale, ...)
    //   所有 SwiftUI Text + Formatter + String(localized:) 自动跟随
    //   V6.12.17 迁移 Copy dict 到 NSLocalizedString 后, 所有 UI 文案会按 language 切换
    var language: String = Language.zhHans.rawValue {
        didSet { defaults.set(language, forKey: UserDefaultsKeys.language) }
    }

    // V6.12.16: computed language enum——typed access 比 rawValue 字符串好用
    var appLanguage: Language {
        get { Language(rawValue: language) ?? .zhHans }
        set { language = newValue.rawValue }
    }

    // MARK: - V6.33.1: Dynamic Type / 字体大小用户偏好
    //   macOS 14+ SwiftUI Dynamic Type — 用户可调 4 档 (紧凑/默认/舒适/超大)
    //   .dynamicTypeSize 环境值影响所有用 semantic font (.body/.caption/.title 等) 的 Text
    //   现有 Typography token 多用 Font.system(size: X) — 不响应 dynamicTypeSize
    //   后续 V6.34 慢慢把 Typography 迁 semantic font, 这次先建基础设施
    var fontScale: String = FontScale.defaultValue.rawValue {
        didSet { defaults.set(fontScale, forKey: UserDefaultsKeys.fontScale) }
    }
    var appFontScale: FontScale {
        get { FontScale(rawValue: fontScale) ?? .defaultValue }
        set { fontScale = newValue.rawValue }
    }

    // MARK: - V6.45: Settings 最后选中 category — 跨 app 重启记忆
    //   之前 @SceneStorage 只在 Settings scene 生命周期内保留, 关 app 后丢失
    //   现在持久化到 UserDefaults, 重启 app 后 Settings 默认打开上次的 category
    var lastSettingsCategory: String = SettingsCategory.general.rawValue {
        didSet { defaults.set(lastSettingsCategory, forKey: UserDefaultsKeys.lastSettingsCategory) }
    }

    // MARK: - V6.39.0 (Settings Refactor): 默认导入位置 (LibrarySettingsView 选择)
    //   nil = 不记忆, 每次 ⌘O 弹 NSOpenPanel; 有值 = ⌘O 自动开这个文件夹
    //   用 file:// URL 持久化 (UserDefaults 接受 String)
    var defaultImportLocation: String? = nil {
        didSet { defaults.set(defaultImportLocation, forKey: UserDefaultsKeys.defaultImportLocation) }
    }

    // MARK: - V6.39.0 (Settings Refactor): 双击照片行为 (GeneralSettingsView 选择)
    //   .immersive: 现有行为, 双击进 ImmersivePhotoView 全屏
    //   .quickLook: macOS Photos 真版行为, 双击进系统 Quick Look panel
    var doubleClickAction: String = DoubleClickAction.defaultValue.rawValue {
        didSet { defaults.set(doubleClickAction, forKey: UserDefaultsKeys.doubleClickAction) }
    }
    var appDoubleClickAction: DoubleClickAction {
        get { DoubleClickAction(rawValue: doubleClickAction) ?? .defaultValue }
        set { doubleClickAction = newValue.rawValue }
    }
    // V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 toggle
    //   关闭 (默认 false): 系统 toolbar, 跟 V6.85 现状一致
    //   开启 (true): .thickMaterial 玻璃 + 顶部 padding 留白, 视觉"浮岛"感
    //   Photos 真版: 浮动模式 toolbar 圆角 capsule + 玻璃 + 顶部居中
    //   SwiftUI 限制: 真 floating capsule 需 AppKit NSToolbar, SwiftUI 用 .thickMaterial + padding 近似
    var floatingToolbar: Bool = false {
        didSet { defaults.set(floatingToolbar, forKey: UserDefaultsKeys.floatingToolbar) }
    }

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
    }

    // MARK: - V5.58-2: reset() 恢复 12 字段到默认
    //
    // V5.57-1 inline UserDefaults 写代码迁到这里——单一真相源
    //   12 字段 (不重置 scrollAnchorPhotoID——per-window 状态, 不应被一键抹掉)
    //   复用 *.defaultValue (Models/{TrashRetentionDays,AppearanceMode,ThumbnailLayoutMode,AccentColor}.swift)
    //   inline literal 默认值与 ContentView.swift @AppStorage 声明对齐
    //   didSet 在 reset 内会触发 → 写回 UserDefaults (与 init 行为一致, didSet 不在 init 触发)
    //
    // V5.98: 删 V5.92 加的 4 个 per-section resetXxx() 方法——per-section reset UI 已删
    //   (SettingsSection 删 onReset 参数), 单一 reset() 由 toolbar "恢复全部为默认" 触发
    //
    func reset() {
        viewModeRaw = ViewMode.grid.rawValue
        showSidebar = true
        // P3-1: 删 showDetail = true reset — 字段已删
        accentColorID = AccentColor.system.rawValue
        trashRetentionDays = TrashRetentionDays.defaultValue.rawValue
        appearanceMode = AppearanceMode.defaultValue.rawValue
        thumbnailSize = 200.0  // V5.30: 240 → 200
        sidebarSelection = "all"
        sortOption = SortOption.filenameAsc.rawValue  // V5.31 default
        thumbnailLayoutMode = ThumbnailLayoutMode.defaultValue.rawValue
        sidebarColumnWidth = 220.0
        // P3-2: 删 detailColumnWidth = 360.0 reset — 字段已删
        // V6.12.16: language 也 reset 到默认 (.zhHans)
        language = Language.zhHans.rawValue
        defaultExportQuality = 0.9
        // V6.74.6: 删 hasShownMarqueeHint reset — hint 浮层整体撤掉, 字段已删
        // V6.22.3 (P2 #10): hasSeenOnboarding 也 reset — V6.70 删字段, 这行删
        // V6.39.0: 新增 2 字段也 reset
        defaultImportLocation = nil
        // V6.95.2 (audit C24): bookmark 字段也 reset — 重置时一并清掉
        importLocationBookmark = nil
        importLocationResolvedPath = nil
        doubleClickAction = DoubleClickAction.defaultValue.rawValue
        fontScale = FontScale.defaultValue.rawValue
        // scrollAnchorPhotoID 不在 reset 范围——是 per-window 状态
    }
}
