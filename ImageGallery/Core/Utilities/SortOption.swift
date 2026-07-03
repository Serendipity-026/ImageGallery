//
//  SortOption.swift
//  ImageGallery
//
//  排序方式（Eagle 化工具栏引入）。
//  7 种排序 = 3 个字段 × 2 个方向 + 1 自定义顺序。Menu 下拉单选。
//

import Foundation

enum SortOption: String, CaseIterable, Identifiable {
    // V6.176.6: 显式 defaultValue (跟 TrashRetentionDays / AppearanceMode / ThumbnailLayoutMode / ExportFormat 范式一致)
    //   真版 default = .filenameAsc (Settings.swift L71: var sortOption: String = SortOption.filenameAsc.rawValue)
    //   跟 enum 内部 L11 "↓ 最新优先（默认）" 注释矛盾 (历史包袱, 注释旧; 真版是 filenameAsc)
    static let defaultValue: SortOption = .filenameAsc

    // 导入时间
    case importedAtDesc   // ↓ 最新优先（注释旧; 真版 default 见 defaultValue = .filenameAsc）
    case importedAtAsc    // ↑ 最早优先

    // 文件名
    case filenameAsc      // A → Z
    case filenameDesc     // Z → A

    // 文件大小
    case fileSizeDesc     // ↓ 最大的优先
    case fileSizeAsc      // ↑ 最小的优先

    // V3.5.D: 手动拖拽排序（按 photo.sortOrder 升序）
    case customOrder

    var id: String { rawValue }

    /// 菜单中显示的标签（含方向箭头）
    var label: String {
        switch self {
        case .importedAtDesc:  return Copy.sortImportedDesc
        case .importedAtAsc:   return Copy.sortImportedAsc
        case .filenameAsc:     return Copy.sortFilenameAsc
        case .filenameDesc:    return Copy.sortFilenameDesc
        case .fileSizeDesc:    return Copy.sortFileSizeDesc
        case .fileSizeAsc:     return Copy.sortFileSizeAsc
        case .customOrder:     return Copy.sortCustomOrder
        // V6.178.1: @unknown default 兜底 — 未来加新 case 时编译 warning 而非 error
        @unknown default:     return Copy.sortImportedDesc  // 默认显示"最新"语义
        }
    }

    /// 工具栏按钮上显示的简短标签
    var shortLabel: String {
        switch self {
        case .importedAtDesc, .importedAtAsc: return Copy.sortCategoryImportTime
        case .filenameAsc, .filenameDesc:     return Copy.sortCategoryFilename
        case .fileSizeDesc, .fileSizeAsc:     return Copy.sortCategoryFileSize
        case .customOrder:                    return Copy.sortCategoryCustom
        // V6.178.1: @unknown default 兜底
        @unknown default:                     return Copy.sortCategoryImportTime
        }
    }

    // V6.95.51 (P3 清理): 删 directionIcon — 0 reader
    //   V5.78 起改用 OptionListItem.iconName (跟 sortCategoryIcon 合并), directionIcon 无人用
    //   之前是方向箭头 (up/down) 单独 helper, 现在 iconName 已含方向

    /// V6.96.8 (P0-2): toolbarIcon 改"字段 + 方向"双信号 (macOS Photos / Finder 真版)
    ///   之前 V5.39.3:
    ///     - filenameAsc/Desc 都用 "doc" — 完全没方向暗示,且 "doc" 跟 Finder 文档 icon 重叠
    ///     - fileSizeDesc/Asc 用 "externaldrive" — 跟"文件大小"语义错位 (externaldrive 是外接磁盘)
    ///   Photos 真版: 字段 icon + 方向 fill (textformat.size.larger/smaller)
    ///   Finder 真版: 方向独立 icon (arrow.up.circle / arrow.down.circle)
    ///   改:
    ///     - filenameDesc: "doc" → "textformat.size.larger" (Z→A 大先,字段+方向)
    ///     - filenameAsc:  "doc" → "textformat.size.smaller" (A→Z 小先)
    ///     - fileSizeDesc: "externaldrive.fill" → "arrow.down.circle.fill" (大先,纯方向)
    ///     - fileSizeAsc:  "externaldrive" → "arrow.up.circle" (小先,纯方向)
    ///   保持:
    ///     - importedAtDesc/Asc: clock.fill/clock (V5.39.3 正确,时间字段 + 方向 fill 表达好)
    ///     - customOrder: arrow.up.arrow.down (V5.87 视觉重量合适)
    var toolbarIcon: String {
        switch self {
        case .importedAtDesc:  return "clock.fill"
        case .importedAtAsc:   return "clock"
        case .filenameDesc:    return "textformat.size.larger"   // V6.96.8 P0-2: 字段+方向
        case .filenameAsc:     return "textformat.size.smaller"  // V6.96.8 P0-2: 字段+方向
        case .fileSizeDesc:    return "arrow.down.circle.fill"   // V6.96.8 P0-2: 方向 icon
        case .fileSizeAsc:     return "arrow.up.circle"          // V6.96.8 P0-2: 方向 icon
        case .customOrder:     return IconNames.arrowUpArrowDown      // V5.87: 视觉重量跟其他 icon 一致
        // V6.178.1: @unknown default 兜底
        @unknown default:     return "clock.fill"               // 默认时间 icon
        }
    }

    /// 切换方向（同字段的 asc ↔ desc），用于 ⌘⇧S 快捷键
    var toggledDirection: SortOption {
        switch self {
        case .importedAtDesc: return .importedAtAsc
        case .importedAtAsc:  return .importedAtDesc
        case .filenameAsc:    return .filenameDesc
        case .filenameDesc:   return .filenameAsc
        case .fileSizeDesc:   return .fileSizeAsc
        case .fileSizeAsc:    return .fileSizeDesc
        case .customOrder:    return .customOrder
        // V6.178.1: @unknown default 兜底 — 未知 case 保持自身 (不切换)
        @unknown default:    return self
        }
    }

    /// V4.37.1: 是否日期相关排序——驱动 PhotoGridView 是否显示日期分组表头
    ///   true:  importedAtDesc/Asc  → 显示 "今天/昨天/本周/..." 段头
    ///   false: filename/size/custom → 平铺一个 LazyVGrid，不分组
    /// 理由: 按字母/大小排序时，日期段头会切碎字母顺序/大小顺序的连续浏览节奏
    var isDateBased: Bool {
        switch self {
        case .importedAtDesc, .importedAtAsc:
            return true
        case .filenameAsc, .filenameDesc, .fileSizeDesc, .fileSizeAsc, .customOrder:
            return false
        // V6.178.1: @unknown default 兜底 — 未知 case 默认非日期 (不显示日期分组)
        @unknown default:
            return false
        }
    }

    /// 对 [Photo] 数组排序（直接 mutate in place 不符合函数式风格，但调用方会丢弃原数组）
    func apply(to photos: [Photo]) -> [Photo] {
        switch self {
        case .importedAtDesc:
            return photos.sorted { $0.importedAt > $1.importedAt }
        case .importedAtAsc:
            return photos.sorted { $0.importedAt < $1.importedAt }
        case .filenameAsc:
            return photos.sorted { $0.filename.localizedStandardCompare($1.filename) == .orderedAscending }
        case .filenameDesc:
            return photos.sorted { $0.filename.localizedStandardCompare($1.filename) == .orderedDescending }
        case .fileSizeDesc:
            return photos.sorted { $0.fileSize > $1.fileSize }
        case .fileSizeAsc:
            return photos.sorted { $0.fileSize < $1.fileSize }
        case .customOrder:
            return photos.sorted { $0.sortOrder < $1.sortOrder }
        // V6.178.1: @unknown default 兜底 — 未知 case 不排序, 保持原顺序
        @unknown default:
            return photos
        }
    }
}
