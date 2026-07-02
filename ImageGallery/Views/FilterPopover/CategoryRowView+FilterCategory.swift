//
//  CategoryRowView+FilterCategory.swift
//  ImageGallery
//
//  V6.163.2: 抽 enum FilterCategory → 独立 file
//    - V4.83.0: 4 类别枚举 (folder / tag / shape / rating)
//    - String rawValue + CaseIterable (遍历) + 自带 title/iconName/symbolName 扩展
//    - 跟 V6.158.1 / V6.159.1 范式一致: 顶层 enum 整块抽到独立 file
//    - 主 file 226 → 204 (-22 行, -10%)
//    - 业务 0 改动, FilterCategory.folder / .title / .iconName 引用不变
//

import Foundation

/// V4.83.0: 4 类别枚举
enum FilterCategory: String, CaseIterable {
    case folder, tag, shape, rating

    var title: String {
        switch self {
        case .folder: return Copy.filterCategoryFolder
        case .tag: return Copy.tagLabel
        case .shape: return Copy.filterCategoryShape
        case .rating: return Copy.filterCategoryRating
        // V6.178.5: @unknown default 兜底 — folder 范式 (筛选首项)
        @unknown default: return Copy.filterCategoryFolder
        }
    }

    var icon: String {
        switch self {
        case .folder: return "folder"
        case .tag: return "tag"
        case .shape: return "rectangle"
        case .rating: return "star"
        // V6.178.5: @unknown default 兜底
        @unknown default: return "folder"
        }
    }
}
