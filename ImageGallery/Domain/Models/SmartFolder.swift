//
//  SmartFolder.swift
//  ImageGallery
//
//  P4.1 NEW: 用户自定义智能文件夹 (Photos.app Smart Album 范式)
//  - 用户在 sidebar 创建, 命名 + 选 filter 组合
//  - sidebar 列出所有 SmartFolder, 点击激活 (sidebarSelection = .smartFolder(uuid))
//  - filter 存 JSON (FilterState 编码), 跟现有 filter UI 复用
//
//  设计要点:
//  - @Model SwiftData 持久化 (跟 Folder / Tag 同层)
//  - 简单字段: id / name / iconName / filterData / order / createdAt
//  - 不用 @Relationship (filter 是值, 不引用其他 @Model)
//  - 排序: order 升序, 同 order 按 createdAt
//

import Foundation
import SwiftData

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor (V6.197.3 plan)
final class SmartFolder: Identifiable {
    // V6.327 (Swift 6 mode 升级): nonisolated 静态常量替代 default value —
    //   @Model 隐式 @MainActor, init 默认值是 @MainActor isolated 静态引用 (IconNames.starFill / FilterState.empty)
    //   Swift 6 mode 报 "main actor-isolated default value in a nonisolated context" warning
    //   修: 提到 file-scope nonisolated static let, init default value 走它
    nonisolated private static let _defaultIconName: String = IconNames.starFill
    nonisolated private static let _defaultFilterState: FilterState = .empty

    /// V1 强制 UUID, 别用 UUID() 兜底 (存 .persistentIdentifier 也可以, 但 UUID 更显式)
    @Attribute(.unique) var id: UUID

    /// 用户起的名字 (e.g. "Family 2024", "Best Landscapes")
    var name: String

    /// SF Symbol name (e.g. "star.fill", "heart.fill", "photo.stack")
    ///  V1 限定 SF Symbol, 不让用户传任意字符串 (避免拼错)
    var iconName: String

    /// filter criteria JSON 编码 (FilterState Codable)
    ///  V1 存完整 FilterState, 跟现有 filter UI 1:1 — 复用 FilterState.filtered() 逻辑
    ///  未来 V2 可以加 SmartFolder 专属 filter (如 "在 folder X 中" 等更细的)
    var filterData: Data

    /// sidebar 显示顺序 (越小越前)
    var order: Int

    /// 创建时间 (排序 tiebreaker)
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        iconName: String = SmartFolder._defaultIconName,
        filterState: FilterState = SmartFolder._defaultFilterState,
        order: Int = 0,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        // V1: 用 JSONEncoder 编码 FilterState — Codable 自动实现 (Equatable + 各字段 Codable)
        // V6.225.1: 用 nonisolated static helper 避免 main actor-isolated conformance warning
        //   FilterState 本身 Sendable + Codable, encode 安全 cross actor
        self.filterData = Self.encodeFilterState(filterState)
        self.order = order
        self.createdAt = createdAt
    }

    /// 解码 filterData → FilterState (失败返 .empty, 不 crash)
    /// V6.225.1: 标 nonisolated — 跟 encodeFilterState 同 pattern, 避免 main actor-isolated warning
    nonisolated var decodedFilter: FilterState {
        Self.decodeFilterState(from: filterData)
    }

    // V6.225.1: 抽 2 个 nonisolated static helper 给 init + decodedFilter 用
    //   Swift 6 mode: @Model class 隐式 @MainActor, 调 Codable.encode/decode 从
    //   nonisolated context 必须显式 wrap, 否则 main actor-isolated conformance warning
    nonisolated private static func encodeFilterState(_ state: FilterState) -> Data {
        (try? JSONEncoder().encode(state)) ?? Data()
    }

    nonisolated private static func decodeFilterState(from data: Data) -> FilterState {
        guard !data.isEmpty,
              let state = try? JSONDecoder().decode(FilterState.self, from: data) else {
            return .empty
        }
        return state
    }

    // MARK: - V6.166.11: updateFilter 复活 — 测试 SmartFolderCreateTests 仍用
    //   行为: 重新编码 FilterState → filterData, 覆盖旧值
    //   等价 init(name:iconName:filterState: order) 的 filterState 参数路径, 但不重建 SwiftData @Model instance
    //   V6.95.51 P3 清理时误判 0 caller, 实际测试仍在
    func updateFilter(_ state: FilterState) {
        self.filterData = Self.encodeFilterState(state)
    }

}

// MARK: - V1 SF Symbol 限定 (P4.1 起步)

/// V1 允许用户选的 SF Symbol (避免拼错)
enum SmartFolderIcon: String, CaseIterable, Identifiable {
    case star = "star.fill"
    case heart = "heart.fill"
    case flame = "flame.fill"
    case leaf = "leaf.fill"
    case starCircle = "star.circle.fill"
    case heartCircle = "heart.circle.fill"
    case bookmark = "bookmark.fill"
    case tag = "tag.fill"
    case folder = "folder.fill"
    case photoStack = "photo.stack.fill"
    case sun = "sun.max.fill"
    case moon = "moon.fill"
    case sparkle = "sparkles"

    var id: String { rawValue }

    /// 显示名 (UI 提示用, V6.37.4 走 Copy)
    var displayName: String {
        switch self {
        case .star: return Copy.smartFolderIconStar
        case .heart: return Copy.smartFolderIconHeart
        case .flame: return Copy.smartFolderIconFlame
        case .leaf: return Copy.smartFolderIconLeaf
        case .starCircle: return Copy.smartFolderIconStarCircle
        case .heartCircle: return Copy.smartFolderIconHeartCircle
        case .bookmark: return Copy.smartFolderIconBookmark
        case .tag: return Copy.smartFolderIconTag
        case .folder: return Copy.smartFolderIconFolder
        case .photoStack: return Copy.smartFolderIconPhotoStack
        case .sun: return Copy.smartFolderIconSun
        case .moon: return Copy.smartFolderIconMoon
        case .sparkle: return Copy.smartFolderIconSparkle
        // V6.178.8b: @unknown default 兜底 — 走 .star (defaultValue 范式, 最常用)
        @unknown default: return Copy.smartFolderIconStar
        }
    }
}
