//
//  QuickLookSelectionResolver.swift
//  ImageGallery
//
//  空格键快速预览的共享顺序规则。网格（AppKit keyDown）、列表（SwiftUI
//  .onKeyPress）与窗口级 surface（gridInputHandling）三个入口共用它，
//  保证「按显示顺序预览 + 从锚点那张开始」在三处完全一致 —— 焦点落在
//  哪一层，空格都应得到同一组、同一顺序的预览项。
//

import Foundation

nonisolated enum QuickLookSelectionResolver {
    /// - orderedIDs: 当前可见图片的显示顺序（稳定 ID）
    /// - fileURLsByID: ID → 文件 URL；缺失的 ID 会被跳过而不是留下空洞
    /// - selectedIDs: 当前选中集
    /// - anchorID: 期望作为起始项的图片；不在选中集或缺失时回落到第一张
    /// - Returns: 有序预览 URL 与对应起始索引；无有效项时返回空数组与 0
    ///
    /// 先按显示序筛出「已选中且能定位到文件」的项，再计算锚点下标，这样
    /// URL 数组与索引严格一一对应；若先收集 URL 再用未过滤的下标定位，
    /// 缺失文件会让起始索引错位到相邻照片。
    static func resolve<ID: Hashable>(
        orderedIDs: [ID],
        fileURLsByID: [ID: URL],
        selectedIDs: Set<ID>,
        anchorID: ID?
    ) -> (fileURLs: [URL], startIndex: Int) {
        let previewable = orderedIDs.compactMap { id -> (id: ID, url: URL)? in
            guard selectedIDs.contains(id), let url = fileURLsByID[id] else { return nil }
            return (id, url)
        }
        let startIndex = anchorID.flatMap { anchor in
            previewable.firstIndex { $0.id == anchor }
        } ?? 0
        return (previewable.map { $0.url }, startIndex)
    }
}
