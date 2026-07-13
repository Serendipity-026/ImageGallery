//
//  Copy+Filter.swift
//  ImageGallery
//
//  FilterPanelView text constants.
//      - Filter dimensions: filterCategoryFolder / filterCategoryShape / filterCategoryRating
//      - Header action: filterPopoverClear
//      - rating segment: filterPopoverMinRating (1 func, 含 %lld 插值 "≥N 星")
//    Reuses Copy.tagLabel, Copy.filter, and Copy.sidebarAll.
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - FilterPanelView — filterCategoryXxx / filterPopoverClear / filterPopoverMinRating
//

import Foundation

extension Copy {
    // MARK: - 筛选面板
    // FilterPanelView — 筛选维度类别 label
    //   注: 复用 Copy.tagLabel ("标签"), Copy.filter ("筛选"), Copy.sidebarAll ("全部")
    static let filterCategoryFolder = String(localized: "filterCategoryFolder", defaultValue: "文件夹")
    static let filterCategoryShape = String(localized: "filterCategoryShape", defaultValue: "形状")
    static let filterCategoryRating = String(localized: "filterCategoryRating", defaultValue: "评分")
    // FilterPanelView — header + clear button
    static let filterPopoverClear = String(localized: "filterPopoverClear", defaultValue: "清除")
    // rating segment "≥N 星" (含 %lld)
    static func filterPopoverMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "filterPopoverMinRating", defaultValue: "≥%lld 星"), rating)
    }
}
