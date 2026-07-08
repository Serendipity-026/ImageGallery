//
//  GridLayout.swift
//  ImageGallery
//
//  V5.29 → V5.47: 纯 layout 算法——输入 + 布局参数 → [GridRow]
//    镜像 macOS Photos.app "NSCollectionViewLayout 算 frame" 模式
//    - 算法与 view 渲染完全分离
//    - 纯函数, 可独立测试
//    - 不依赖 SwiftUI View / SwiftData context
//
//  Why 独立 struct (不放 PhotoGridView 内部 helper)：
//    V5.14 教训——@MainActor struct 内 helper 方法触 test bundle 失败
//    pure value type + 无 @MainActor + 测试用普通 struct——避开 V5.14 bug
//
//  V6.462: 对照 macOS Photos "所有照片" 修正为 fixed-column grid:
//    - 每行列数由 availableWidth / thumbnailSize 档位决定
//    - 同一行每个 cell 等宽等高, 满行 item 数稳定
//    - 末行不足时自然靠左, 不拉伸
//
//  2 个 computeRows 重载：
//    - computeRows(from photos: [Photo]) — 生产用, 调 [PhotoGridItem] 版本
//    - computeRows(from items: [PhotoGridItem]) — 纯函数, 测试不依赖 SwiftData
//

import Foundation
import CoreGraphics

/// 纯 layout 算法——输入 + 布局参数, 输出分组后的 row 列表
struct GridLayout: Equatable, Sendable {
    let availableWidth: CGFloat
    let rowHeight: CGFloat
    let cellSpacing: CGFloat
    let layoutMode: ThumbnailLayoutMode

    // MARK: - 生产入口 (从 Photo)

    /// 输入照片, 输出分组后的 rows
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — domain facade ([Photo] → [PhotoGridItem] → rows) + 纯函数 ([PhotoGridItem] → rows) 测试入口
    func computeRows(from photos: [Photo]) -> [GridRow] {
        let items: [PhotoGridItem] = photos.map { photo in
            PhotoGridItem(
                id: photo.id,
                aspectRatio: Self.aspectRatio(of: photo),
                width: 0  // 占位, 下面覆盖
            )
        }
        return computeRows(from: items)
    }

    // MARK: - 纯函数 (从 PhotoGridItem, 测试用)

    /// 纯函数: 输入 items, 输出 rows
    /// V5.29-3: 测试入口——不依赖 SwiftData, 可独立单测
    /// V5.36 → V5.39 → V5.39.5: 按 layoutMode 分发到不同算法
    /// V6.12.14: ThumbnailLayoutMode 加 .list 后 switch 需要 exhaustive
    ///   .list 实际不调 GridLayout (ContentViewModel 切 viewMode = .list 后用 PhotoListView)
    ///   防御性返回空数组——若逻辑漏掉, render 阶段显示空 grid, 用户可见 bug
    func computeRows(from items: [PhotoGridItem]) -> [GridRow] {
        switch layoutMode {
        case .squareFit:
            return computeFixedColumnRows(items: items)
        case .list:
            // 防御: 不应到达——若到达, 返空数组让上层 render 空 grid
            // (实际由 ContentViewModel.onLayoutModeChange 保证切到 .list 时同步 viewMode = .list)
            return []
        // V6.202: @unknown default 兜底 — 未来 ThumbnailLayoutMode 加新 case 返空
        @unknown default: return []
        }
    }

    // MARK: - Fixed Column Photo Grid

    /// macOS Photos "所有照片" 风格固定列数网格。
    /// cell 宽高一致, 每个满行 item 数一致; 图片内容仍在 cell 内按比例渲染。
    private func computeFixedColumnRows(items: [PhotoGridItem]) -> [GridRow] {
        guard availableWidth > 0, rowHeight > 0 else { return [] }

        let cellSize = SquareLayout.cellSize(
            availableWidth: availableWidth,
            rowHeight: rowHeight,
            cellSpacing: cellSpacing
        )
        let columns = max(1, Int(floor((availableWidth + cellSpacing) / (cellSize + cellSpacing))))
        var rows: [GridRow] = []
        var current: [PhotoGridItem] = []

        func laidOutItem(_ item: PhotoGridItem) -> PhotoGridItem {
            return PhotoGridItem(
                id: item.id,
                aspectRatio: item.aspectRatio,
                width: cellSize
            )
        }

        for item in items {
            current.append(laidOutItem(item))
            if current.count == columns {
                rows.append(GridRow(items: current, rowHeight: cellSize))
                current.removeAll(keepingCapacity: true)
            }
        }

        if !current.isEmpty {
            rows.append(GridRow(items: current, rowHeight: cellSize))
        }

        return rows
    }

    /// V5.16: 单张照片宽高比 (aspectRatio 为 0 或缺省时 fallback 1.0)
    static func aspectRatio(of photo: Photo) -> CGFloat {
        let h = photo.height
        guard h > 0 else { return 1.0 }
        return CGFloat(photo.width) / CGFloat(h)
    }
}

/// 单行 cell 列表
/// V5.29: Identifiable 走首个 cell id——SwiftUI ForEach 需要稳定 id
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

/// 单 cell 数据
/// V5.29: id 走 Photo.id (UUID)——view 层用 id 做 photos.first(where:) lookup
///   命名避开 SwiftUI.GridItem (用于 LazyVGrid 冲突)
/// V5.29-3: width 默认 0——测试可直接传 aspectRatio, 算 width 由 GridLayout 接管
struct PhotoGridItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let aspectRatio: CGFloat
    var width: CGFloat  // 由 GridLayout 算出, 测试可传 0
}
