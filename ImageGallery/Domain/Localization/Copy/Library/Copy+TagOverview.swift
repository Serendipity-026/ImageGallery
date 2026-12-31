//
//  Copy+TagOverview.swift
//  ImageGallery
//
//  Tag overview and tag merge copy.
//

import Foundation

extension Copy.Library {
    // MARK: - 标签概览

    static let tagOverviewEmptyTitle = String(localized: "tagOverviewEmptyTitle", defaultValue: "还没有标签")
    static let tagOverviewEmptyMessage = String(localized: "tagOverviewEmptyMessage", defaultValue: "创建标签后，可用它快速筛选和整理素材。")
    static let tagOverviewNoResults = String(localized: "tagOverviewNoResults", defaultValue: "没有匹配的标签")
    static let tagOverviewNoResultsMessage = String(localized: "tagOverviewNoResultsMessage", defaultValue: "换一个关键词试试。")
    static let tagOverviewFrequent = String(localized: "tagOverviewFrequent", defaultValue: "常用标签")
    static let tagOverviewUnused = String(localized: "tagOverviewUnused", defaultValue: "未使用标签")
    static let tagOverviewSearch = String(localized: "tagOverviewSearch", defaultValue: "搜索标签")

    // MARK: - 标签合并

    static let tagMergeInto = String(localized: "tagMergeInto", defaultValue: "合并到…")
    static let tagMergeTitle = String(localized: "tagMergeTitle", defaultValue: "合并标签")
    /// 源标签名用 `%@` 占位，避免把运行时插值写进 defaultValue 导致翻译丢失变量。
    static func tagMergeMessage(_ sourceName: String) -> String {
        String.localizedStringWithFormat(
            String(localized: "tagMergeMessage", defaultValue: "“%@”关联的照片会保留并添加到目标标签，原标签随后会被删除。"),
            sourceName
        )
    }
    static let tagMergeDestination = String(localized: "tagMergeDestination", defaultValue: "合并到")
    static let tagMergeChoose = String(localized: "tagMergeChoose", defaultValue: "选择目标标签")
    static let tagMergeConfirm = String(localized: "tagMergeConfirm", defaultValue: "合并")
}
