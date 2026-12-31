//
//  SortOption.swift
//  ImageGallery
//
//  排序方式（Eagle 化工具栏引入）。
//  7 种排序 = 3 个字段 × 2 个方向 + 1 自定义顺序。Menu 下拉单选。
//

import Foundation

enum SortOption: String, CaseIterable, Identifiable {
    // 显式默认值，和 Settings 初始值保持一致。
    static let defaultValue: SortOption = .filenameAsc

    // 有效拍摄时间（保留 raw value 以兼容已存储偏好）
    case importedAtDesc   // ↓ 最新优先
    case importedAtAsc    // ↑ 最早优先

    // 文件名
    case filenameAsc      // A → Z
    case filenameDesc     // Z → A

    // 文件大小
    case fileSizeDesc     // ↓ 最大的优先
    case fileSizeAsc      // ↑ 最小的优先

    // 手动拖拽排序（按 photo.sortOrder 升序）
    case customOrder

    var id: String { rawValue }

    /// 菜单中显示的标签（含方向箭头）
    var label: String {
        switch self {
        case .importedAtDesc:  return Copy.Navigation.sortImportedDesc
        case .importedAtAsc:   return Copy.Navigation.sortImportedAsc
        case .filenameAsc:     return Copy.Navigation.sortFilenameAsc
        case .filenameDesc:    return Copy.Navigation.sortFilenameDesc
        case .fileSizeDesc:    return Copy.Navigation.sortFileSizeDesc
        case .fileSizeAsc:     return Copy.Navigation.sortFileSizeAsc
        case .customOrder:     return Copy.Navigation.sortCustomOrder
        // 未来加新 case 时走兜底显示。
        @unknown default:     return Copy.Navigation.sortImportedDesc  // 默认显示"最新"语义
        }
    }

    /// 工具栏按钮上显示的简短标签
    var shortLabel: String {
        switch self {
        case .importedAtDesc, .importedAtAsc: return Copy.Navigation.sortCategoryImportTime
        case .filenameAsc, .filenameDesc:     return Copy.Navigation.sortCategoryFilename
        case .fileSizeDesc, .fileSizeAsc:     return Copy.Navigation.sortCategoryFileSize
        case .customOrder:                    return Copy.Navigation.sortCategoryCustom
        @unknown default:                     return Copy.Navigation.sortCategoryImportTime
        }
    }

    /// 给"方向"专用 icon (arrow.up / arrow.down)，跟 toolbarIcon 互补。
    /// customOrder 没方向，用双向箭头表达 "no direction"。
    var directionIcon: String {
        switch self {
        case .importedAtDesc, .fileSizeDesc:    return "arrow.down"           // ↓ 降序
        case .importedAtAsc, .fileSizeAsc:     return "arrow.up"             // ↑ 升序
        case .filenameDesc:                    return "arrow.down"           // Z→A 降序
        case .filenameAsc:                     return "arrow.up"             // A→Z 升序
        case .customOrder:                     return "arrow.up.arrow.down"  // 双向
        @unknown default:                     return "arrow.down"
        }
    }

    /// 工具栏 icon 用字段或方向信号表达当前排序。
    /// filename 用统一字段 icon，具体方向由 popover row 表达。
    var toolbarIcon: String {
        switch self {
        case .importedAtDesc:  return "clock.fill"
        case .importedAtAsc:   return "clock"
        case .filenameDesc:    return IconNames.textformat
        case .filenameAsc:     return IconNames.textformat
        case .fileSizeDesc:    return "arrow.down.circle.fill"
        case .fileSizeAsc:     return "arrow.up.circle"
        case .customOrder:     return IconNames.arrowUpArrowDown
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
        @unknown default:    return self
        }
    }

    /// 是否日期相关排序，驱动主内容区是否显示日期分组表头。
    ///   true:  importedAtDesc/Asc  → 按有效拍摄时间显示 "今天/昨天/本周/..." 段头
    ///   false: filename/size/custom → 平铺一个 LazyVGrid，不分组
    /// 理由: 按字母/大小排序时，日期段头会切碎字母顺序/大小顺序的连续浏览节奏
    var isDateBased: Bool {
        switch self {
        case .importedAtDesc, .importedAtAsc:
            return true
        case .filenameAsc, .filenameDesc, .fileSizeDesc, .fileSizeAsc, .customOrder:
            return false
        @unknown default:
            return false
        }
    }

    /// 对 [Photo] 数组排序（直接 mutate in place 不符合函数式风格，但调用方会丢弃原数组）
    func apply(
        to photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    ) -> [Photo] {
        switch self {
        case .importedAtDesc:
            return photos.sorted {
                (metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt)
                    > (metadataByPhotoID[$1.id]?.capturedAt ?? $1.importedAt)
            }
        case .importedAtAsc:
            return photos.sorted {
                (metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt)
                    < (metadataByPhotoID[$1.id]?.capturedAt ?? $1.importedAt)
            }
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
        @unknown default:
            return photos
        }
    }
}
