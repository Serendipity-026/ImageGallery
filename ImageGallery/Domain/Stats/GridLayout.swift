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
//  V6.463: Photos 风格 fixed-column grid
//    - columns = floor((availableWidth + spacing) / (rowHeight + spacing))
//    - 每个 cell 统一 width = height = cell 大小 (按可用宽度 / columns)
//    - 每行 cell 数量稳定 (= columns), 末行不足也按 cellSize 渲染 (左对齐)
//    - 图片在 cell 内按 aspectRatio .fit 渲染 (letterbox 不裁切)
//    - 原 V6.470 是 justified: 每行按图片宽高比拉伸, 末行靠左; 数量不稳
//    - 用户需求: "每行显示图片数量一致" — Photos 风格 fixed-column 视觉稳定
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
        let items: [PhotoGridItem] = photos.map { photo in
            PhotoGridItem(
                id: photo.id,
                aspectRatio: Self.aspectRatio(of: photo),
                width: 0
            )
        }
        return computeRows(from: items)
    }

    // MARK: - 纯函数 (从 PhotoGridItem, 测试用)

    /// 纯函数: 输入 items, 输出 rows
    /// V6.463: 改为 fixed-column (Photos 风格) — 每行 cell 数量稳定
    ///   列数 = floor((availableWidth + spacing) / (rowHeight + spacing))
    ///   cellSize = (availableWidth - (cols - 1) * spacing) / cols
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

    // MARK: - Fixed-Column Photo Grid (V6.463)

    /// macOS Photos.app "所有照片" 风格 fixed-column grid
    /// - 每行 cell 数量稳定 (= columns)
    /// - 所有 cell 等宽等高 (= cellSize)
    /// - 末行 cell 数量 ≤ columns, 仍按 cellSize 渲染 (左侧对齐)
    /// - 图片内容按 aspectRatio 在 cell 内 .fit 渲染 (letterbox 不裁切)
    private func computeFixedColumnRows(items: [PhotoGridItem]) -> [GridRow] {
        guard availableWidth > 0, rowHeight > 0 else { return [] }

        // 1 个 cell 在栅格中最小占位: rowHeight + cellSpacing
        // 列数 = (可用宽度 + 1 个 spacing) / 1 个 cell 占位
        let minCellSpan: CGFloat = rowHeight + cellSpacing
        let columns: Int = max(1, Int((availableWidth + cellSpacing) / minCellSpan))
        // 实际 cell 宽度: (可用宽度 - (列数 - 1) 个间距) / 列数
        let actualSpacing: CGFloat = cellSpacing * CGFloat(columns - 1)
        let cellSize: CGFloat = max(1, (availableWidth - actualSpacing) / CGFloat(columns))

        var rows: [GridRow] = []
        var current: [PhotoGridItem] = []

        for item in items {
            current.append(item)
            if current.count >= columns {
                rows.append(makeFixedColumnRow(items: current, cellSize: cellSize))
                current.removeAll(keepingCapacity: true)
            }
        }
        if !current.isEmpty {
            rows.append(makeFixedColumnRow(items: current, cellSize: cellSize))
        }

        return rows
    }

    /// 构造一行 cell — 每个 cell 等宽等高 (cellSize)
    private func makeFixedColumnRow(items: [PhotoGridItem], cellSize: CGFloat) -> GridRow {
        let laidOut = items.map { item in
            PhotoGridItem(
                id: item.id,
                aspectRatio: item.aspectRatio,
                width: cellSize
            )
        }
        return GridRow(items: laidOut, rowHeight: cellSize)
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
