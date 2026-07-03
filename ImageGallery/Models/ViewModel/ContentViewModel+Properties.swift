//
//  ContentViewModel+Properties.swift
//  ImageGallery
//
//  V6.119.3: 抽 settings 镜像 wrapper 4 var 到独立 file
//    - viewMode: V3.6.13 ViewMode 包装 (从 viewModeRaw 解析, 反向同步 layoutMode)
//    - appearanceMode: V3.6.22 外观模式
//    - accentColor: V4.13.0 强调色 (从 accentColorID 解析)
//    - layoutMode: V5.17 缩略图布局模式
//    跟 audit C11 ContentView 抽 +Properties 同范式 (V6.96.43.2) — 跨 file extension
//    0 access control 调整, settings 字段访问 (get/set) 行为 0 改
//
//  关联字段 (主 file):
//    - settings: UserSettings (L72, 13 keys @AppStorage 镜像)
//    主 file 留 sidebarColumnWidth 单独 wrapper (L136-141, V3.6.13 起)
//    主 file 留 MARK 注释占位 (Settings 镜像 wrapper / 列宽约束 / V5.53 Core + Import funcs)
//

import Foundation
import SwiftUI

extension ContentViewModel {
    /// V3.6.13: viewMode 包装 (从 viewModeRaw 字符串解析)
    var viewMode: ViewMode {
        get { ViewMode(rawValue: settings.viewModeRaw) ?? .grid }
        set {
            settings.viewModeRaw = newValue.rawValue
            // V6.22.6 (Bug 1): 反向同步 layoutMode — 修 "工具栏模式跟实际视图不同步" bug
            switch newValue {
            case .list:     self.layoutMode = .list
            case .grid:     self.layoutMode = .squareFit
            case .timeline: break  // timeline 不动 layoutMode
            // V6.201: @unknown default 兜底 — 未来 ViewMode 加新 case 走 .grid (跟 layoutMode 同步)
            @unknown default: break
            }
        }
    }

    /// V3.6.22: 外观模式
    var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: settings.appearanceMode) ?? .system
    }

    /// V4.13.0: 强调色 (从 accentColorID 解析)
    var accentColor: AccentColor {
        AccentColor(rawValue: settings.accentColorID) ?? .system
    }

    /// V5.17: 缩略图布局模式 (从 storedLayoutModeRaw 解析)
    var layoutMode: ThumbnailLayoutMode {
        get { ThumbnailLayoutMode(rawValue: settings.thumbnailLayoutMode) ?? .defaultValue }
        set { settings.thumbnailLayoutMode = newValue.rawValue }
    }
}
