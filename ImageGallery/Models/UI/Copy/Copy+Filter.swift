//
//  Copy+Filter.swift
//  ImageGallery
//
//  V6.148.2: 抽 Copy V6.37.6 Filter (筛选 popover) 段 → Copy+Filter.swift
//    V6.37.6: 筛选 popover (12 行, 跟 FilterUnifiedPopoverController / FilterCategory 配对)
//      - FilterCategory 4 类别 label: filterCategoryFolder / filterCategoryShape / filterCategoryRating (3 let)
//      - FilterUnifiedPopoverController header: filterPopoverClear (1 let)
//      - rating segment: filterPopoverMinRating (1 func, 含 %lld 插值 "≥N 星")
//    复用 Copy.tagLabel / Copy.filter / Copy.sidebarAll (在 V6.145.3 Copy+Sidebar.swift)
//    之前在 Copy+Workflow.swift (跟 V6.37.5-8 4 MARK 段 同 file, V6.148.1 抽走 V6.37.5)
//    抽出理由: Filter (筛选 popover) 独立 — 跟 ActionBar (V6.148.1) + Grid+Empty (V6.148.3) 主题归类
//    范式: enum Copy extension (跟 V6.148.1 范式一致)
//    0 业务改动, 0 调用方变化 (Copy.filterCategoryXxx / Copy.filterPopoverClear / Copy.filterPopoverMinRating 直接访问 OK)
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - FilterUnifiedPopoverController (Views/Filter) — filterCategoryXxx / filterPopoverClear / filterPopoverMinRating 配对
//

import Foundation

extension Copy {
    // MARK: - V6.37.6: 筛选 popover
    // FilterCategory — 4 个筛选维度类别 label
    //   注: 复用 Copy.tagLabel ("标签"), Copy.filter ("筛选"), Copy.sidebarAll ("全部")
    static let filterCategoryFolder = String(localized: "filterCategoryFolder", defaultValue: "文件夹")
    static let filterCategoryShape = String(localized: "filterCategoryShape", defaultValue: "形状")
    static let filterCategoryRating = String(localized: "filterCategoryRating", defaultValue: "评分")
    // FilterUnifiedPopoverController — header + clear button
    static let filterPopoverClear = String(localized: "filterPopoverClear", defaultValue: "清除")
    // rating segment "≥N 星" (含 %lld)
    static func filterPopoverMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "filterPopoverMinRating", defaultValue: "≥%lld 星"), rating)
    }
}
