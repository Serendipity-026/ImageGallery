//
//  Copy+Filter.swift
//  ImageGallery
//
//  FilterPanelView text constants.
//      - Filter dimensions: filterCategoryFolder / filterCategoryShape / filterCategoryRating
//      - Header action: activeFiltersClear (复用 Copy+Storage)
//      - rating segment: filterPopoverMinRating (1 func, 含 %lld 插值 "≥N 星")
//    Reuses Copy.tagLabel, Copy.filter, and Copy.sidebarAll.
//
//  关联字段:
//    - Copy enum (Models/UI/Copy.swift)
//    - FilterPanelView — filterCategoryXxx / filterPopoverMinRating / activeFiltersClear
//

import Foundation

extension Copy {
    // MARK: - 筛选面板
    // FilterPanelView — 筛选维度类别 label
    //   注: 复用 Copy.tagLabel ("标签"), Copy.filter ("筛选"), Copy.sidebarAll ("全部")
    static let filterCategoryFolder = String(localized: "filterCategoryFolder", defaultValue: "文件夹")
    static let filterCategoryShape = String(localized: "filterCategoryShape", defaultValue: "形状")
    static let filterCategoryRating = String(localized: "filterCategoryRating", defaultValue: "评分")
    // FilterPanelView — header + rating controls
    static let filterMinimumRating = String(localized: "filterMinimumRating", defaultValue: "最低评分")
    static let filterCloseLabel = String(localized: "filterCloseLabel", defaultValue: "关闭筛选")
    static let filterShowAllRatings = String(localized: "filterShowAllRatings", defaultValue: "显示全部评分")
    static let shapeLandscape = String(localized: "shapeLandscape", defaultValue: "横向")
    static let shapePortrait = String(localized: "shapePortrait", defaultValue: "竖向")
    static let shapeSquare = String(localized: "shapeSquare", defaultValue: "方形")
    static let shapeOther = String(localized: "shapeOther", defaultValue: "其他")
    static func filterShowMinimumRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(
            String(localized: "filterShowMinimumRating", defaultValue: "显示 %lld 星及以上"),
            rating
        )
    }
    // rating segment "≥N 星" (含 %lld)
    static func filterPopoverMinRating(_ rating: Int) -> String {
        String.localizedStringWithFormat(String(localized: "filterPopoverMinRating", defaultValue: "≥%lld 星"), rating)
    }
}
