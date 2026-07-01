//
//  Settings+Reset.swift
//  ImageGallery
//
//  V6.122.3: 抽 reset() 恢复 16 字段到默认到独立 file
//    V5.58-2 起步: V5.57-1 inline UserDefaults 写代码迁到这里 — 单一真相源
//    V5.98: 删 V5.92 加的 4 个 per-section resetXxx() 方法 — per-section reset UI 已删
//    V6.39.0: 新增 defaultImportLocation / doubleClickAction 字段也 reset
//    V6.95.2 (audit C24): bookmark 字段也 reset — 重置时一并清掉
//    V6.12.16: language 也 reset 到默认 (.zhHans)
//    0 access control 调整 — 走跨 file extension func
//
//  关联字段 (主 file + extension):
//    - defaults: UserDefaults (L37)
//    - *.defaultValue (Models/{TrashRetentionDays,AppearanceMode,ThumbnailLayoutMode,AccentColor,ExportFormat,FontScale,DoubleClickAction}.swift)
//    - didSet 在 reset 内会触发 → 写回 UserDefaults (与 init 行为一致, didSet 不在 init 触发)
//    - 不重置 scrollAnchorPhotoID — per-window 状态, 不应被一键抹掉
//

import Foundation
import SwiftUI

extension UserSettings {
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
