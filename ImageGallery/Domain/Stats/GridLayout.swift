//
//  GridLayout.swift
//  ImageGallery
//
//  V5.29 -> V5.47: 布局算法模块 — 纯函数, 从输入 + 布局参数生成 [GridRow]
//    镜像 macOS Photos.app "NSCollectionViewLayout 算 frame" 模式:
//    - 算法与 view 渲染完全分离
//    - 纯函数, 可独立测试
//    - 不依赖 SwiftUI View / SwiftData context
//
//  Fixed-column photo grid
//    - 每行列数由可用宽度和目标缩略图尺寸决定
//    - 同一网格中的 cell 宽度一致，照片在 cell 内保持原始比例显示
//    - 最后一行保持相同 cell 尺寸、自然左对齐，不强行拉伸
//    - Why 独立 struct: V5.14 教训 — pure value type 避免 @MainActor helper bug
//
//  2 个 computeRows 重载:
//    - computeRows(from photos: [Photo]) — 生产用入口
//    - computeRows(from items: [PhotoGridItem]) — 纯函数, 测试独立

import Foundation
import CoreGraphics

struct GridLayout: Equatable, Sendable {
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
            // 防御: 不应到达 — 由 ContentViewModel.onLayoutModeChange
            // 保证切到 .list 时同步 viewMode = .list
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

    /// V5.16: 单张照片宽高比 (aspectRatio 为 0 或缺省时 fallback 1.0)
    static func aspectRatio(of photo: Photo) -> CGFloat {
        let h = photo.height
        guard h > 0 else { return 1.0 }
        return CGFloat(photo.width) / CGFloat(h)
    }
}

// MARK: - GridRow (单行 cell 列表)
/// V5.29: Identifiable 走首个 cell id — SwiftUI ForEach 需要稳定 id
struct GridRow: Identifiable, Equatable, Sendable {
    let id: UUID
    let items: [PhotoGridItem]
    let rowHeight: CGFloat

    init(items: [PhotoGridItem], rowHeight: CGFloat) {
        // 空 row 用 UUID() 兜底 (GridLayout 不会产生空 row, 但留防御)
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
/// V5.29: id 走 Photo.id (UUID) — view 层用 id 做 photos.first(where:) lookup
///   命名避开 SwiftUI.GridItem (用于 LazyVGrid 冲突)
/// V5.29-3: width 默认 0 — 测试可直接传 aspectRatio, 算 width 由 GridLayout 接管
struct PhotoGridItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let aspectRatio: CGFloat
    var width: CGFloat  // 由 GridLayout 算出, 测试可传 0
}
