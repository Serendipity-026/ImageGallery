//
//  Settings+Reset.swift
//  ImageGallery
//
//  Restores user settings to their default values.
//
//  关联字段 (主 file + extension):
//    - defaults: UserDefaults (L37)
//    - *.defaultValue (Models/{TrashRetentionDays,AppearanceMode,ThumbnailLayoutMode,AccentColor,ExportFormat,FontScale}.swift)
//    - didSet 在 reset 内会触发 → 写回 UserDefaults (与 init 行为一致, didSet 不在 init 触发)
//    - 不重置 scrollAnchorPhotoID — per-window 状态, 不应被一键抹掉
//

import Foundation
import SwiftUI

extension UserSettings {
    // MARK: - Reset

    /// 恢复全局设置；不重置 scrollAnchorPhotoID 这类 per-window 状态。
    func reset() {
        viewModeRaw = ViewMode.grid.rawValue
        showSidebar = true
        showDetail = true
        accentColorID = AccentColor.system.rawValue
        trashRetentionDays = TrashRetentionDays.defaultValue.rawValue
        appearanceMode = AppearanceMode.defaultValue.rawValue
        thumbnailSize = 200.0
        sidebarSelection = "all"
        sortOption = SortOption.filenameAsc.rawValue
        thumbnailLayoutMode = ThumbnailLayoutMode.defaultValue.rawValue
        sidebarColumnWidth = 220.0
        detailColumnWidth = 360.0
        language = Language.zhHans.rawValue
        defaultExportQuality = 0.9
        defaultImportLocation = nil
        importLocationBookmark = nil
        importLocationResolvedPath = nil
        fontScale = FontScale.defaultValue.rawValue
        // scrollAnchorPhotoID 不在 reset 范围——是 per-window 状态
    }
}
