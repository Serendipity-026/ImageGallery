//
//  Settings+Other.swift
//  ImageGallery
//
//  V6.169.1: 修 Swift "Extensions must not contain stored properties" 编译错
//    之前 +Other.swift 含 8 stored (scrollAnchorPhotoID / legacyMigrationFailed / language / fontScale /
//    lastSettingsCategory / defaultImportLocation / doubleClickAction / floatingToolbar) — 全部错放在 extension
//    8 stored 全部搬回 Settings.swift 主 file
//    本 file 0 业务段, 保留头记录拆分史
//

import Foundation
