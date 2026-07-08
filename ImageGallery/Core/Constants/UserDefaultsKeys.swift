//
//  UserDefaultsKeys.swift
//  ImageGallery
//
//  V6.95.1: UserDefaults keys 集中化 (audit item C22)
//
//  之前: 22+ 个 key 散落在 Models/Settings.swift didSet 块 + ImageGalleryApp.swift AppDelegate
//         + RecentPhotosStore.swift 私有 static let; 改 key 字符串需多文件同步, 易 typo 漂移
//  现在: 单一真相源, 改 key 字符串只改一处
//
//  约束 (与项目 0-dep + @MainActor + @Observable 一致):
//   - enum (无 case) + static let 不可变 String —— 编译期类型安全
//   - 不引入新依赖
//   - 不破坏现有 @AppStorage 调用方 (ContentView 等仍用字符串, 这是 SwiftUI 限制,
//     改 @AppStorage 需要 view 端 binding 重构, 不在 C22 范围)
//
//  分组:
//   - Window frame  (4 keys, 从 AppDelegate 迁来)
//   - Settings      (22 keys, 从 Settings.swift 迁来)
//   - Recent photos (1 key, 从 RecentPhotosStore 迁来)
//
//  已废弃 (保留作为注释, 防误用):
//   - "hasSeenOnboarding" — V6.22.3 后不再读写, 老 key 变 orphan
//

import Foundation

/// V6.95.1: UserDefaults key 集中化 (audit C22)
enum UserDefaultsKeys {
    // MARK: - Window frame (V3.7.1: NSWindowDelegate 持久化)
    static let windowSizeWidth  = "imageGalleryWindowSizeW"
    static let windowSizeHeight = "imageGalleryWindowSizeH"
    static let windowPosX       = "imageGalleryWindowPosX"
    static let windowPosY       = "imageGalleryWindowPosY"

    // MARK: - Settings (V5.52-2: @AppStorage 镜像到 UserSettings @Observable)
    static let viewModeRaw           = "viewModeRaw"
    static let showSidebar           = "showSidebar"
    // V6.166.6: 恢复 showDetail key (V6.95.1 P3-1 误删 — 测试 UserSettingsTests 仍用)
    static let showDetail            = "showDetail"
    static let accentColorID         = "accentColorID"
    static let trashRetentionDays    = "trashRetentionDays"
    static let appearanceMode        = "appearanceMode"
    static let thumbnailSize         = "thumbnailSize"
    static let sidebarSelection      = "sidebarSelection"
    static let sortOption            = "sortOption"
    static let thumbnailLayoutMode   = "thumbnailLayoutMode"
    static let sidebarColumnWidth    = "sidebarColumnWidth"
    static let autoDeduplicate       = "autoDeduplicate"
    static let autoGenerateThumbnails = "autoGenerateThumbnails"
    static let defaultExportFormat   = "defaultExportFormat"
    static let defaultExportQuality  = "defaultExportQuality"
    // V6.166.6: 恢复 detailColumnWidth key (V6.95.1 P3-2 误删 — 测试期望)
    static let detailColumnWidth     = "detailColumnWidth"
    static let scrollAnchorPhotoID   = "scrollAnchorPhotoID"
    static let language              = "language"
    static let fontScale             = "fontScale"
    static let lastSettingsCategory  = "lastSettingsCategory"
    static let defaultImportLocation = "defaultImportLocation"
    // V6.95.2 (audit C24): 沙盒下绝对路径跨 launch 失效, 改存 security-scoped bookmark
    //   Settings.importLocationBookmark 用 .withSecurityScope 创建 + 启动时 resolve
    //   defaultImportLocation 字段保留 deprecated, 由 init() 一次性 read-then-erase 升级
    static let importLocationBookmark = "importLocationBookmark"
    // V6.169.10: bookmark 解析出来的实际路径 — 跟 defaultImportLocation 区别 (audit 集中 key)
    //   跨 launch 持久化, 启动时 init() 一次性 read 同步到 importLocationResolvedPath
    static let importLocationResolvedPath = "importLocationResolvedPath"
    // V6.95.12 (V-4 P2 T11): toolbar 浮动 capsule 模式 — 用户 toggle
    //   开启: toolbar 用 .thickMaterial 玻璃 + 顶部 padding 留白 (浮岛感)
    //   关闭: 系统默认 toolbar (跟 V6.85 现状一致)
    //   Photos 真版: Settings 切换 "Floating window" 风格
    static let floatingToolbar       = "floatingToolbar"
    // V6.169.20: legacyMigrationFailed — V6.139 加的标志位, init() 启动期检测旧路径升级失败设 true, ContentViewModel 启动时弹 toast
    //   之前 V6.169.16 修 Settings+Init 时引用了这个 key 但 UserDefaultsKeys 没建字段, 编译器之前 sandbox swiftc 不验证, Xcode 26.6 报"no member"
    static let legacyMigrationFailed = "legacyMigrationFailed"

    // MARK: - V6.299: 缩略图 layout 6 字段 (P0 大重构)
    //   缩略图 Picker/Slider 设置改走 @Observable UserSettings (跟 V6.5 范式一致)
    //   改 settings.thumbnailSpacing 替代 hardcoded `let cellSpacing: CGFloat = 4`
    static let thumbnailSpacing     = "thumbnailSpacing"
    static let thumbnailCornerRadius = "thumbnailCornerRadius"
    static let showFilename          = "showFilename"
    static let showFavoriteBadge     = "showFavoriteBadge"
    static let asyncThumbnailCache   = "asyncThumbnailCache"
    static let thumbnailCacheQuality = "thumbnailCacheQuality"

    // MARK: - V6.299: 导入 2 字段 (P0 大重构)
    //   导入 Picker/Toggle 设置改走 @Observable UserSettings
    //   readEXIF 控制是否读取 EXIF (决定 defaultTimeSource 是否生效)
    static let readEXIF              = "readEXIF"
    static let defaultTimeSource     = "defaultTimeSource"

    // MARK: - V6.307: 图库 3 字段 (P0 大重构收口 — 替 V6.304 临时挪用)
    //   V6.304 Library 4 项中 2-4 项用 autoDeduplicate / autoGenerateThumbnails / legacyMigrationFailed
    //     当 toggle 替身, 字段语义不对 (autoDeduplicate 是"跳过重复", 不是"复制原图")
    //   V6.307 加 3 个真字段:
    //   - copyOnImport: 导入时复制原图到 app 图库 (跟 macOS Photos 真版一致, 默认 true)
    //   - keepOriginalPath: 导入后保留原文件访问路径 (即使已复制, 默认 false)
    //   - detectMissingFiles: 启动时扫描图库检测缺失文件, 标记 (默认 true)
    static let copyOnImport          = "copyOnImport"
    static let keepOriginalPath      = "keepOriginalPath"
    static let detectMissingFiles    = "detectMissingFiles"

    // MARK: - Recent photos (V4.36.x: File > Open Recent 菜单)
    static let recentPhotosPaths = "recentPhotos.paths"

    // MARK: - 已知废弃 key (V6.95.1 注释, 防误用)
    /// V6.95.2 (audit C24): V6.39.1 起的默认导入位置存的是 file:// 绝对路径
    ///   沙盒下 V6.95.0 后跨 launch 失效; 一次性读出来升级成 bookmark 后清掉
    ///   不要恢复成 active 字段; 老 key 走 migration 逻辑后即变 orphan
    static let deprecatedDefaultImportLocationString = "defaultImportLocation"
    /// V6.39.0: 旧双击行为设置 key。预览分支移除后不再读写, 老 key 保持 orphan。
    static let deprecatedDoubleClickAction = "doubleClickAction"
    // P3-16: 删 deprecatedHasSeenOnboarding — V6.22.3 后 0 读写, 老 key 变 orphan 无害
    //   注释里写"防误用"但 codebase 已稳定 8+ 个 commit, 复用风险 0
}
