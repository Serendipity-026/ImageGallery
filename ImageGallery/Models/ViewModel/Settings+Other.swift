//
//  Settings+Other.swift
//  ImageGallery
//
//  V6.122.3: 抽其他偏好 7 字段 + 4 typed wrapper 到独立 file
//    - scrollAnchorPhotoID: V5.55-2 P0 滚动位置保留 (per-window 状态, reset 不重置)
//    - legacyMigrationFailed: V6.139 旧 defaultImportLocation → bookmark 迁移失败标志
//    - language / appLanguage: V6.12.16 App 语言 (简体中文 / 繁體中文 / English)
//    - fontScale / appFontScale: V6.33.1 Dynamic Type / 字体大小 4 档
//    - lastSettingsCategory: V6.45 Settings 最后选中 category — 跨 app 重启记忆
//    - defaultImportLocation: V6.39.0 默认导入位置 (LibrarySettingsView 选择, 旧 string)
//    - doubleClickAction / appDoubleClickAction: V6.39.0 双击照片行为
//    - floatingToolbar: V6.95.12 toolbar 浮动 capsule 模式 toggle
//    跟 V6.122.1/2 (+Bookmark/+Appearance/+Layout) 同范式
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file):
//    - defaults: UserDefaults (L37)
//    - UserDefaultsKeys (Config/UserDefaultsKeys.swift)
//    - Language / FontScale / SettingsCategory / DoubleClickAction
//

import Foundation
import SwiftUI

extension UserSettings {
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
}
