//
//  UserSettingsTests.swift
//  ImageGalleryTests
//
//  V5.58-2: UserSettings 单元测试
//  覆盖: init() 从 UserDefaults 读, didSet 写回, reset() 恢复 12 字段, scrollAnchorPhotoID 不被 reset
//  全部不需 ModelContainer——纯 UserDefaults 字段验证
//

import Testing
import Foundation
@testable import ImageGallery

// V6.19.6: 加 @Suite(.serialized) — 避免 parallel test 共享 isolatedDefaults 状态
//   defaultImportLocation_initFromUserDefaults 写入值后, parallel 跑的
//   defaultImportLocation_defaultsToNil 可能读到上次的值导致 fail
//   ContentViewModel*Tests 同款 pattern (memory: swift-testing-userdefaults-parallel-crash)
@MainActor
@Suite(.serialized)
struct UserSettingsTests {
    @Test func advancedVisibilityBelongsToGeneralPreferences() {
        let defaults = FakeUserDefaults()
        let settings = UserSettings(defaults: defaults)
        settings.showsAdvancedSettings = true
        settings.resetViewingPreferences()
        settings.resetLibraryPreferences()
        #expect(UserSettings(defaults: defaults).showsAdvancedSettings)
        settings.reset()
        #expect(!UserSettings(defaults: defaults).showsAdvancedSettings)
    }


    // V6.14.7: 改 isolatedDefaults pattern (跟 ContentViewModel*Tests 同源)
    //   之前用 UserDefaults.standard + clearUserDefaults helper, 并行 test 互相污染
    //   跟 ImageLoaderTests 的 ThumbnailCache.shared 撞车 — singleton 状态共享
    //   改 static let isolatedDefaults: UserDefaults = FakeUserDefaults()
    //   每 test 显式传 UserSettings(defaults: isolatedDefaults)
    @MainActor
    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()
    // V6.166.6: 恢复 showDetail + detailColumnWidth 到 isolation 列表 (V6.95.1 误删字段后回滚)
    private static let userSettingsKeys: [String] = [
        "viewModeRaw", "showSidebar", "showDetail", "accentColorID",
        "trashRetentionDays", "appearanceMode", "thumbnailSize",
        "sidebarSelection", "sortOption", "thumbnailLayoutMode",
        "sidebarColumnWidth", "detailColumnWidth", "autoDeduplicate",
        "autoGenerateThumbnails", "defaultExportFormat",
        "defaultExportQuality", "scrollAnchorPhotoID",
        // V6.166.17 (P0 fix): 加 legacyMigrationFailed / importLocationBookmark / importLocationResolvedPath / defaultImportLocation
        //   之前 userSettingsKeys 漏, 上一个 test (e.g. defaultImportLocation_initFromUserDefaults) 设 defaultImportLocation
        //   → Settings.init() 走 legacy migration → sandbox 下 bookmark 创建失败 → legacyMigrationFailed = true
        //   写回 isolatedDefaults; 下一个 test (e.g. legacyMigrationFailed_defaultsToFalse) isolatedSettings() 不清该 key
        //   → init 读回 legacyMigrationFailed = true, 跟期望 false 不符
        //   范式跟 V6.166.6 (showDetail / detailColumnWidth) 复活字段一致: 加进 isolation list
        "legacyMigrationFailed", "importLocationBookmark", "importLocationResolvedPath",
        "defaultImportLocation", "fontScale",
        "language", "lastSettingsCategory", "floatingToolbar",
        "thumbnailSpacing", "thumbnailCornerRadius", "showFilename",
        "asyncThumbnailCache", "thumbnailCacheQuality",
        "readEXIF", "defaultTimeSource", "copyOnImport", "keepOriginalPath",
        "detectMissingFiles"
    ]
    private static func isolatedSettings() -> UserSettings {
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return UserSettings(defaults: isolatedDefaults)
    }

    // MARK: - init() 行为

    @Test func init_withEmptyUserDefaults_usesFieldDefaults() {
        let settings = Self.isolatedSettings()
        #expect(settings.viewModeRaw == ViewMode.grid.rawValue)
        #expect(settings.showSidebar == true)
        // V5.60-1: showDetail 默认改 true (用户要求"详情面板常驻")
        #expect(settings.showDetail == true)
        #expect(settings.accentColorID == AccentColor.system.rawValue)
        #expect(settings.trashRetentionDays == TrashRetentionDays.defaultValue.rawValue)
        #expect(settings.appearanceMode == AppearanceMode.defaultValue.rawValue)
        #expect(settings.thumbnailSize == 175.0)
        #expect(settings.sidebarSelection == "all")
        #expect(settings.sortOption == SortOption.filenameAsc.rawValue)
        #expect(settings.sidebarColumnWidth == 220.0)
        #expect(settings.detailColumnWidth == 360.0)
        #expect(settings.scrollAnchorPhotoID == nil)
    }

    @Test func thumbnailPreferencesSurviveReloadBetweenPresets() {
        let defaults = FakeUserDefaults()
        let original = UserSettings(defaults: defaults)
        original.thumbnailSize = 176
        original.thumbnailSpacing = 9
        original.thumbnailCornerRadius = 8
        original.showFilename = true
        original.showImageKindBadges = true
        original.showKindBadges = false

        let restored = UserSettings(defaults: defaults)
        #expect(restored.thumbnailSize == 176)
        #expect(restored.thumbnailSpacing == 9)
        #expect(restored.thumbnailCornerRadius == 8)
        #expect(restored.showFilename)
        #expect(restored.showImageKindBadges)
        #expect(!restored.showKindBadges)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSize) == 176)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailSpacing) == 9)
        #expect(defaults.double(forKey: UserDefaultsKeys.thumbnailCornerRadius) == 8)
    }

    @Test func init_withPopulatedUserDefaults_readsStoredValues() {
        // 提前 set isolatedDefaults 几个 key——验证 init() 读到了
        let defaults = Self.isolatedDefaults
        defaults.set(ViewMode.list.rawValue, forKey: "viewModeRaw")
        defaults.set(false, forKey: "showSidebar")
        defaults.set(true, forKey: "showDetail")
        defaults.set(AccentColor.purple.rawValue, forKey: "accentColorID")
        defaults.set(150.0, forKey: "thumbnailSize")
        defaults.set("uuid-12345", forKey: "scrollAnchorPhotoID")

        let settings = UserSettings(defaults: defaults)
        #expect(settings.viewModeRaw == ViewMode.list.rawValue, "viewModeRaw 应读 UserDefaults")
        #expect(settings.showSidebar == false, "showSidebar 应读 UserDefaults")
        #expect(settings.showDetail == true, "showDetail 应读 UserDefaults")
        #expect(settings.accentColorID == AccentColor.purple.rawValue, "accentColorID 应读 UserDefaults")
        #expect(settings.thumbnailSize == 150.0, "有效的连续缩略图尺寸应保留")
        #expect(settings.scrollAnchorPhotoID == "uuid-12345", "scrollAnchorPhotoID 应读 UserDefaults")
    }

    @Test func init_withInvalidPickerRawValues_normalizesToDefaults() {
        _ = Self.isolatedSettings()
        let defaults = Self.isolatedDefaults
        defaults.set("invalid-view", forKey: UserDefaultsKeys.viewModeRaw)
        defaults.set("invalid-sort", forKey: UserDefaultsKeys.sortOption)
        defaults.set(999, forKey: UserDefaultsKeys.thumbnailCacheQuality)
        defaults.set("invalid-time-source", forKey: UserDefaultsKeys.defaultTimeSource)

        let settings = UserSettings(defaults: defaults)

        #expect(settings.viewModeRaw == ViewMode.grid.rawValue)
        #expect(settings.sortOption == SortOption.defaultValue.rawValue)
        #expect(settings.thumbnailCacheQuality == ThumbnailCacheQuality.defaultValue.rawValue)
        #expect(settings.defaultTimeSource == DefaultTimeSource.defaultValue.rawValue)
        #expect(defaults.string(forKey: UserDefaultsKeys.viewModeRaw) == ViewMode.grid.rawValue)
        #expect(defaults.string(forKey: UserDefaultsKeys.sortOption) == SortOption.defaultValue.rawValue)
        #expect(defaults.integer(forKey: UserDefaultsKeys.thumbnailCacheQuality) == ThumbnailCacheQuality.defaultValue.rawValue)
        #expect(defaults.object(forKey: UserDefaultsKeys.defaultTimeSource) == nil)
    }

    @Test func init_withEmptyScrollAnchorString_treatsAsNil() {
        // 空字符串应当 nil 处理 (避免脏数据)
        Self.isolatedDefaults.set("", forKey: "scrollAnchorPhotoID")
        let settings = UserSettings(defaults: Self.isolatedDefaults)
        #expect(settings.scrollAnchorPhotoID == nil, "空字符串应被当 nil 处理")
    }

    // MARK: - didSet 写回 UserDefaults

    @Test func setViewModeRaw_writesToUserDefaults() {
        let settings = Self.isolatedSettings()
        settings.viewModeRaw = ViewMode.list.rawValue
        #expect(Self.isolatedDefaults.string(forKey: "viewModeRaw") == ViewMode.list.rawValue,
                "改 viewModeRaw 后 didSet 应写回 UserDefaults")
    }

    @Test func setShowSidebar_writesToUserDefaults() {
        let settings = Self.isolatedSettings()
        settings.showSidebar = false
        #expect(Self.isolatedDefaults.bool(forKey: "showSidebar") == false,
                "改 showSidebar 后 didSet 应写回 UserDefaults")
    }

    // MARK: - reset() 行为

    @Test func reset_restoresAllTwelveFieldsToDefault() {
        let settings = Self.isolatedSettings()

        // 改一堆值 (非默认)
        settings.viewModeRaw = ViewMode.list.rawValue
        settings.showSidebar = false
        settings.showDetail = true
        settings.accentColorID = AccentColor.red.rawValue
        settings.trashRetentionDays = 90
        settings.appearanceMode = AppearanceMode.dark.rawValue
        settings.thumbnailSize = 250.0
        settings.sidebarSelection = "folder:xxx"
        settings.sortOption = SortOption.fileSizeDesc.rawValue
        settings.sidebarColumnWidth = 300.0
        settings.detailColumnWidth = 500.0

        settings.reset()

        #expect(settings.viewModeRaw == ViewMode.grid.rawValue)
        #expect(settings.showSidebar == true)
        // V5.60-1: reset() 同步 showDetail 回新默认 true
        #expect(settings.showDetail == true)
        #expect(settings.accentColorID == AccentColor.system.rawValue)
        #expect(settings.trashRetentionDays == TrashRetentionDays.defaultValue.rawValue)
        #expect(settings.appearanceMode == AppearanceMode.defaultValue.rawValue)
        #expect(settings.thumbnailSize == 175.0)
        #expect(settings.sidebarSelection == "all")
        #expect(settings.sortOption == SortOption.filenameAsc.rawValue)
        #expect(settings.sidebarColumnWidth == 220.0)
        #expect(settings.detailColumnWidth == 360.0)
    }

    @Test func reset_preservesScrollAnchorPhotoID() {
        let settings = Self.isolatedSettings()
        settings.scrollAnchorPhotoID = "photo-uuid-abc"

        settings.reset()

        #expect(settings.scrollAnchorPhotoID == "photo-uuid-abc",
                "scrollAnchorPhotoID 是 per-window 状态, reset 不应抹掉")
    }

    @Test func reset_writesToUserDefaultsViaDidSet() {
        let settings = Self.isolatedSettings()
        // 改值触发 didSet
        settings.viewModeRaw = ViewMode.list.rawValue
        settings.thumbnailSize = 250.0

        settings.reset()

        // 验证 reset() 内部赋值也走 didSet → UserDefaults 同步回滚
        #expect(Self.isolatedDefaults.string(forKey: "viewModeRaw") == ViewMode.grid.rawValue)
        #expect(Self.isolatedDefaults.double(forKey: "thumbnailSize") == 175.0)
    }

    // MARK: - V6.39.0: 默认导入位置

    @Test func defaultImportLocation_defaultsToNil() {
        let settings = Self.isolatedSettings()
        #expect(settings.defaultImportLocation == nil)
    }

    @Test func defaultImportLocation_writesToUserDefaults() {
        let settings = Self.isolatedSettings()
        settings.defaultImportLocation = "file:///tmp/photos"
        #expect(settings.defaultImportLocation == "file:///tmp/photos")
        #expect(Self.isolatedDefaults.string(forKey: "defaultImportLocation") == "file:///tmp/photos")
    }

    @Test func defaultImportLocation_initFromUserDefaults() {
        Self.isolatedDefaults.set("file:///Users/x/Photos", forKey: "defaultImportLocation")
        let settings = UserSettings(defaults: Self.isolatedDefaults)
        #expect(settings.defaultImportLocation == "file:///Users/x/Photos")
    }

    @Test func deprecatedDoubleClickAction_isRemovedByMigration() {
        Self.isolatedDefaults.set("legacyPreview", forKey: UserDefaultsKeys.deprecatedDoubleClickAction)
        _ = UserSettings(defaults: Self.isolatedDefaults)
        #expect(Self.isolatedDefaults.object(forKey: UserDefaultsKeys.deprecatedDoubleClickAction) == nil)
    }

    @Test func appViewMode_typedWrapperRoundtripsThroughRawValue() {
        let settings = Self.isolatedSettings()
        settings.appViewMode = .list
        #expect(settings.viewModeRaw == ViewMode.list.rawValue)
        #expect(settings.appViewMode == .list)
        settings.appViewMode = .list
        #expect(settings.viewModeRaw == ViewMode.list.rawValue)
    }

    @Test func appTrashRetentionDays_typedWrapperRoundtripsThroughRawValue() {
        let settings = Self.isolatedSettings()
        settings.appTrashRetentionDays = .sevenDays
        #expect(settings.trashRetentionDays == 7)
        #expect(Self.isolatedDefaults.integer(forKey: "trashRetentionDays") == 7)
        #expect(settings.appTrashRetentionDays == .sevenDays)
    }

    @Test func appTrashRetentionDays_normalizesAValueThatIsNotAnOption() {
        // The picker binds the enum, but the stored value is an Int written by
        // an older build, a defaults edit, or a migration. Without the fallback
        // the window would show no selection at all, and every "N 天后自动
        // 清除" string would format a number no option offers.
        Self.isolatedDefaults.set(5, forKey: "trashRetentionDays")
        let settings = UserSettings(defaults: Self.isolatedDefaults)
        #expect(settings.appTrashRetentionDays == TrashRetentionDays.defaultValue)
    }

    @Test func reset_clearsNewFields() {
        let settings = Self.isolatedSettings()
        settings.defaultImportLocation = "file:///tmp/x"
        settings.appFontScale = .large
        settings.reset()
        #expect(settings.defaultImportLocation == nil)
        #expect(settings.appFontScale == .defaultValue)
        // V6.39.0: scrollAnchorPhotoID 不在 reset 范围 (跟之前一致)
        settings.scrollAnchorPhotoID = "abc-123"
        settings.reset()
        #expect(settings.scrollAnchorPhotoID == "abc-123")
    }

    // V6.58 (audit P1.1): fontScale UserDefaults 重启后保留
    //   之前 V6.33.1 加的字段漏了 init reader — didSet 写得起作用但重启读不回来
    @Test func fontScale_persistsAcrossInit() {
        // 隔离 UserDefaults (跟其他 test 用同一个 isolatedDefaults, 但用 removeObject 防止污染)
        Self.isolatedDefaults.removeObject(forKey: "fontScale")
        Self.isolatedDefaults.set("large", forKey: "fontScale")

        let settings = UserSettings(defaults: Self.isolatedDefaults)
        #expect(settings.appFontScale == .large, "V6.58: fontScale 应从 UserDefaults 读回")
    }

    // MARK: - V6.140: 跨进程一致性 (写 → 新实例读)

    /// V6.140: 跨进程一致性 — UserSettings A 写字段 → UserSettings B 读同字段
    ///   模拟"app 关闭再开"场景, 验证 UserDefaults 持久化路径对所有 12+ 字段都生效
    @Test func crossInstance_initReadsShowSidebar_writtenByPreviousInstance() {
        let a = Self.isolatedSettings()
        a.showSidebar = false
        let b = UserSettings(defaults: Self.isolatedDefaults)
        #expect(b.showSidebar == false, "showSidebar=false 应跨实例持久化")
    }

    @Test func crossInstance_initReadsTrashRetentionDays_writtenByPreviousInstance() {
        let a = Self.isolatedSettings()
        a.trashRetentionDays = 30
        let b = UserSettings(defaults: Self.isolatedDefaults)
        #expect(b.trashRetentionDays == 30, "trashRetentionDays=30 应跨实例持久化")
    }

    // MARK: - V6.140: V6.139 legacyMigrationFailed 字段配套

    /// V6.140: 配套 V6.139 — legacyMigrationFailed 写 true → 新实例读 true
    ///   init() 失败路径设 true, 重启不重置 (只有 ContentViewModel.checkLegacyMigrationFailed 重置)
    @Test func legacyMigrationFailed_defaultsToFalse() {
        let s = Self.isolatedSettings()
        #expect(s.legacyMigrationFailed == false, "新实例默认 false (无 legacy 迁移失败)")
    }

    @Test func legacyMigrationFailed_persistsAcrossInit() {
        let a = Self.isolatedSettings()
        a.legacyMigrationFailed = true
        let b = UserSettings(defaults: Self.isolatedDefaults)
        #expect(b.legacyMigrationFailed == true, "legacyMigrationFailed=true 应跨实例持久化")
    }

    // MARK: - V6.140: orphan key 行为 (V6.95.1 删字段时遗留 @AppStorage 数据)

    /// V6.166.6: 字段复活 (V6.95.1 误删) — 验证老用户 stored showDetail 值被新字段读取
    ///   之前 V6.95.1 删字段时没清 UserDefaults 老 key; 字段复活后 init() 必须能读回 stored 值
    @Test func showDetail_initReadsStoredValueFromUserDefaults() {
        // 模拟老用户: V6.95.1 之前 UserDefaults 存了 showDetail=false
        // V6.166.17 (P0 fix): 改用 UserSettings(defaults: isolatedDefaults) 直接读
        //   之前用 Self.isolatedSettings() — 内部先 removeObject(forKey: showDetail) 把刚 set 的值清掉
        //   → init 读 nil → 走默认 true → 跟期望 false 不符
        //   范式跟同文件 init_withPopulatedUserDefaults_readsStoredValues L86-105 一致
        Self.isolatedDefaults.set(false, forKey: "showDetail")
        let s = UserSettings(defaults: Self.isolatedDefaults)
        #expect(s.showDetail == false, "V6.166.6: 老用户 stored showDetail=false 应被新字段读回")
    }

    /// V6.166.6: 字段复活 — 验证老用户 stored detailColumnWidth 值被新字段读取
    @Test func detailColumnWidth_initReadsStoredValueFromUserDefaults() {
        // V6.166.17 (P0 fix): 跟 showDetail_initReadsStoredValueFromUserDefaults 同根因
        //   改用 UserSettings(defaults: isolatedDefaults) 直接读, 避开 isolatedSettings() 清键
        Self.isolatedDefaults.set(500.0, forKey: "detailColumnWidth")
        let s = UserSettings(defaults: Self.isolatedDefaults)
        #expect(s.detailColumnWidth == 500.0, "V6.166.6: 老用户 stored detailColumnWidth=500 应被新字段读回")
    }

    /// V6.166.6: 字段复活后, UserDefaults stored 值被 init 读回, 但 init 不会主动清除 key
    ///   (didSet 只在字段被赋值时触发, init 阶段读 existing value 不写)
    ///   后续写其他字段时 (e.g. showSidebar=false), showDetail 的 stored 值仍应保留
    @Test func showDetail_storedValuePersists_acrossUnrelatedWrites() {
        // V6.166.17 (P0 fix): 跟 showDetail_initReadsStoredValueFromUserDefaults 同根因
        //   改用 UserSettings(defaults: isolatedDefaults) 直接读
        Self.isolatedDefaults.set(false, forKey: "showDetail")
        let s = UserSettings(defaults: Self.isolatedDefaults)
        // 触发一次写入其他字段
        s.showSidebar = false
        // 验证: showDetail stored 值仍存在 (init 只读不写, 后续写其他字段不连带清)
        #expect(Self.isolatedDefaults.object(forKey: "showDetail") != nil,
                "V6.166.6: showDetail stored 值不应被无关写入清除")
    }
}
