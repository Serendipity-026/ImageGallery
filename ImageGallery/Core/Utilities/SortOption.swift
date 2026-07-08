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

    /// V6.166.11: directionIcon 复活 — V6.95.51 P3 清理时误判 0 reader, 测试 SortOptionTests 仍用
    ///   行为: 给"方向"专用 icon (arrow.up / arrow.down), 跟 toolbarIcon (字段+方向) 互补
    ///   customOrder 没方向 → 用 sortCategoryCustom 静态 icon (用双向箭头表达 "no direction")
    var directionIcon: String {
        switch self {
        case .importedAtDesc, .fileSizeDesc:    return "arrow.down"           // ↓ 降序
        case .importedAtAsc, .fileSizeAsc:     return "arrow.up"             // ↑ 升序
        case .filenameDesc:                    return "arrow.down"           // Z→A 降序
        case .filenameAsc:                     return "arrow.up"             // A→Z 升序
        case .customOrder:                     return "arrow.up.arrow.down"  // 双向
        // V6.178.1: @unknown default 兜底 — 未知 case 走 down (跟默认 importedAtDesc 语义)
        @unknown default:                     return "arrow.down"
        }
    }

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
        // V6.459.9.14 (P0 toolbar sort icon bug fix): 修 filenameAsc/Desc 错误 icon
        //   之前 V6.96.8 P0-2: filenameAsc → "textformat.size.smaller", filenameDesc → "textformat.size.larger"
        //     bug: 用户报"工具栏的排序UI图标显示蓝色" + "文件名的UI图标显示为'小'"
        //     真因 1: textformat.size.smaller SF Symbol 视觉是"小 A"字符, 用户感知"小"+"字符" — 跟文件名排序语义错位
        //     真因 2: toolbar button .toggled 时 symbol 走 accent tint + medium weight (V6.95.7)
        //              + V6.459.9.13 新增 1pt accent shadow @ 0.18 opacity
        //              → 视觉整体偏蓝 (系统 accent 是 blue), 用户报"显示蓝色"
        //     Photos 真版 macOS Sonoma+ sort 视觉: toolbar button 不显示 field icon, 只显示方向
        //       (arrow.up = A→Z, arrow.down = Z→A), field 通过 popover row Label 表达
        //   修:
        //     - filenameDesc: 用 IconNames.characterBubble 或 textformat + arrow.down 组合
        //       实际可用 SF Symbol: "textformat" (A 字符, 简洁) — 单一字段 icon, 方向由 popover direction 表达
        //     - filenameAsc/Desc 都用 "textformat" — 字段 icon 统一, 方向走 popover direction
        //       (跟 clock.fill/clock 一样 — 字段 icon, 方向由 fill/no-fill 表达)
        //     - 这样 toolbar button 显示 textformat (无 accent shadow 时), .toggled 后 accent tint + 1pt shadow 整体仍是 "A"
        //   行为兼容: popover 4 行 + toolbar button icon 视觉一致, 用户一眼看出现 sort 是 filename
        switch self {
        case .importedAtDesc:  return "clock.fill"
        case .importedAtAsc:   return "clock"
        case .filenameDesc:    return IconNames.textformat         // V6.459.9.14: 字段 icon 统一, 方向由 popover 表达
        case .filenameAsc:     return IconNames.textformat         // V6.459.9.14: 字段 icon 统一, 方向由 popover 表达
        case .fileSizeDesc:    return "arrow.down.circle.fill"      // V6.96.8 P0-2: 方向 icon
        case .fileSizeAsc:     return "arrow.up.circle"             // V6.96.8 P0-2: 方向 icon
        case .customOrder:     return IconNames.arrowUpArrowDown    // V5.87: 视觉重量跟其他 icon 一致
        // V6.178.1: @unknown default 兜底
        @unknown default:     return "clock.fill"                  // 默认时间 icon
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
