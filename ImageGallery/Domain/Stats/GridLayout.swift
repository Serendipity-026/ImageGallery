//
//  GridLayout.swift
//  ImageGallery
//
//  Pure grid layout algorithm.
//  Produces fixed-column rows from photo data or test-only grid items without
//  depending on SwiftUI views or SwiftData context.

import Foundation
import CoreGraphics

nonisolated struct GridLayout: Equatable, Sendable {
    let availableWidth: CGFloat
    let rowHeight: CGFloat
    let cellSpacing: CGFloat
    let layoutMode: ThumbnailLayoutMode

    // MARK: - 生产入口 (从 Photo)

    /// 输入照片, 输出分组后的 rows
    // access-scan: ignore duplicate_member Swift 合法 func 重载
    func computeRows(from photos: [Photo]) -> [GridRow] {
        var seenIDs = Set<UUID>()
        let items: [PhotoGridItem] = photos.compactMap { photo in
            guard seenIDs.insert(photo.id).inserted else { return nil }
            return PhotoGridItem(
                id: photo.id,
                aspectRatio: Self.aspectRatio(of: photo),
                width: 0
            )
        }
        return computeRows(from: items)
    }

    // MARK: - 纯函数 (从 PhotoGridItem, 测试用)

    /// 纯函数: 输入 items, 输出 rows
    /// 按目标缩略图尺寸计算固定列数；每行 cell 数量一致，末行除外。
    func computeRows(from items: [PhotoGridItem]) -> [GridRow] {
        switch layoutMode {
        case .squareFit:
            return computeFixedColumnRows(items: items)
        case .list:
            // Defensive fallback: list mode is handled by a separate view mode.
            return []
        @unknown default:
            return []
        }
    }

    // MARK: - Fixed-column Photo Grid

    private func computeFixedColumnRows(items: [PhotoGridItem]) -> [GridRow] {
        guard availableWidth > 0, rowHeight > 0 else { return [] }

        let columnCount = max(1, Int((availableWidth + cellSpacing) / (rowHeight + cellSpacing)))
        let cellWidth = min(rowHeight, availableWidth)
        var rows: [GridRow] = []
        rows.reserveCapacity(Int(ceil(Double(items.count) / Double(columnCount))))

        var index = items.startIndex
        while index < items.endIndex {
            let end = items.index(index, offsetBy: columnCount, limitedBy: items.endIndex) ?? items.endIndex
            let rowItems = items[index..<end].map { item in
                PhotoGridItem(
                    id: item.id,
                    aspectRatio: Self.sanitizedAspectRatio(item.aspectRatio),
                    width: cellWidth
                )
            }
            rows.append(GridRow(items: rowItems, rowHeight: rowHeight))
            index = end
        }

        return rows
    }

    private static func sanitizedAspectRatio(_ value: CGFloat) -> CGFloat {
        guard value.isFinite, value > 0 else { return 1 }
        return value
    }

    /// 单张照片宽高比，缺失高度时 fallback 1.0。
    static func aspectRatio(of photo: Photo) -> CGFloat {
        let h = photo.height
        guard h > 0 else { return 1.0 }
        return CGFloat(photo.width) / CGFloat(h)
    }
}

// MARK: - GridRow (单行 cell 列表)
/// A rendered grid row. The first cell id provides a stable SwiftUI identity.
nonisolated struct GridRow: Identifiable, Equatable, Sendable {
    let id: UUID
    let items: [PhotoGridItem]
    let rowHeight: CGFloat

    init(items: [PhotoGridItem], rowHeight: CGFloat) {
        // Empty rows should not be produced, but keep a stable defensive fallback.
        self.id = items.first?.id ?? UUID()
        self.items = items
        self.rowHeight = rowHeight
    }

    /// 含 cell 间距的实际渲染宽度
    func renderedWidth(spacing: CGFloat) -> CGFloat {
        guard !items.isEmpty else { return 0 }
        return items.reduce(0) { $0 + $1.width } + CGFloat(items.count - 1) * spacing
    }
}

// MARK: - PhotoGridItem (单 cell 数据)
/// Single cell layout data. Named to avoid colliding with SwiftUI.GridItem.
nonisolated struct PhotoGridItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let aspectRatio: CGFloat
    var width: CGFloat  // 由 GridLayout 算出, 测试可传 0
}
