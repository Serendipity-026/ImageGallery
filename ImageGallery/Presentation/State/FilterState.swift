//
//  FilterState.swift
//  ImageGallery
//
//  工具栏筛选按钮的 5 维筛选配置
//  - folders / tags / shapes（多选 Set）
//  - minRating（单值 0-5；0 = 无筛选，1-5 = ≥N 星）与 favoritesOnly
//
//  筛选语义：
//  - 维度内 OR（如 folder=[A,B] → A 或 B）
//  - 维度间 AND（folder A + tag #x + 横图 + ≥4 星 → 必须全部满足）
//
//  持久化：session-only，不写 UserDefaults / SwiftData
//  关闭 app 后清空——本次会话内保留
//
//  设计：struct + 值类型（与 SelectionState 同款模式）
//

import Foundation

nonisolated struct FilterState: Equatable, Hashable, Codable, Sendable {
    var folders: Set<UUID> = []
    var tags: Set<UUID> = []
    var shapes: Set<PhotoShape> = []
    /// 0 = 无评分筛选；1-5 = ≥N 星
    var minRating: Int = 0
    /// 仅显示收藏；与评分完全独立。
    var favoritesOnly: Bool = false

    init(
        folders: Set<UUID> = [],
        tags: Set<UUID> = [],
        shapes: Set<PhotoShape> = [],
        minRating: Int = 0,
        favoritesOnly: Bool = false
    ) {
        self.folders = folders
        self.tags = tags
        self.shapes = shapes
        self.minRating = minRating
        self.favoritesOnly = favoritesOnly
    }

    static let empty = FilterState()

    /// 任一维度非空
    var isActive: Bool {
        !folders.isEmpty || !tags.isEmpty || !shapes.isEmpty || minRating > 0 || favoritesOnly
    }

    /// chip 数 = 工具栏角标数
    /// rating 是单值所以 +0 或 +1
    var activeCount: Int {
        folders.count + tags.count + shapes.count + (minRating > 0 ? 1 : 0) + (favoritesOnly ? 1 : 0)
    }

    /// 单 chip 维度枚举（用于 FilterPanelView 当前筛选区逐个移除）
    enum Dimension: Equatable, Hashable {
        case folder(UUID)
        case tag(UUID)
        case shape(PhotoShape)
        case rating  // 单值；× 直接清 0
        case favorite
    }

    /// 反向删除单 chip
    mutating func remove(_ dim: Dimension) {
        switch dim {
        case .folder(let id): folders.remove(id)
        case .tag(let id): tags.remove(id)
        case .shape(let s): shapes.remove(s)
        case .rating: minRating = 0
        case .favorite: favoritesOnly = false
        // 未来 Dimension 加新 case 时保持 no-op 兜底。
        @unknown default: break
        }
    }

    /// 清空全部
    mutating func removeAll() {
        self = .empty
    }

    private enum CodingKeys: String, CodingKey {
        case folders, tags, shapes, minRating, favoritesOnly
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        folders = try values.decodeIfPresent(Set<UUID>.self, forKey: .folders) ?? []
        tags = try values.decodeIfPresent(Set<UUID>.self, forKey: .tags) ?? []
        shapes = try values.decodeIfPresent(Set<PhotoShape>.self, forKey: .shapes) ?? []
        minRating = try values.decodeIfPresent(Int.self, forKey: .minRating) ?? 0
        favoritesOnly = try values.decodeIfPresent(Bool.self, forKey: .favoritesOnly) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(folders, forKey: .folders)
        try values.encode(tags, forKey: .tags)
        try values.encode(shapes, forKey: .shapes)
        try values.encode(minRating, forKey: .minRating)
        try values.encode(favoritesOnly, forKey: .favoritesOnly)
    }
}
