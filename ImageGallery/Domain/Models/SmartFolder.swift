//
//  SmartFolder.swift
//  ImageGallery
//
//  用户自定义智能文件夹。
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

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
final class SmartFolder: Identifiable {
    // Keep default values nonisolated because @Model classes are MainActor
    // inferred, while init default arguments are evaluated from nonisolated contexts.
    nonisolated private static let _defaultIconName: String = IconNames.starFill
    nonisolated private static let _defaultFilterState: FilterState = .empty

    /// 使用显式 UUID 作为业务标识。
    @Attribute(.unique) var id: UUID

    /// 用户起的名字 (e.g. "Family 2024", "Best Landscapes")
    var name: String

    /// SF Symbol name (e.g. "star.fill", "heart.fill", "photo.stack")
    /// 限定 SF Symbol，避免用户传任意字符串。
    var iconName: String

    /// filter criteria JSON 编码 (FilterState Codable)
    /// 存完整 FilterState，跟现有 filter UI 1:1，复用 FilterState.filtered() 逻辑。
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
        // Encode through a nonisolated helper to avoid actor-isolated Codable warnings.
        self.filterData = Self.encodeFilterState(filterState)
        self.order = order
        self.createdAt = createdAt
    }

    /// 解码 filterData → FilterState (失败返 .empty, 不 crash)
    nonisolated var decodedFilter: FilterState {
        Self.decodeFilterState(from: filterData)
    }

    // Nonisolated helpers keep Codable work callable from init defaults and tests.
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

    /// 重新编码 FilterState → filterData 覆盖旧值. 等价 init 的 filterState 参数路径,
    /// 但不重建 SwiftData @Model instance.
    func updateFilter(_ state: FilterState) {
        self.filterData = Self.encodeFilterState(state)
    }

}

// MARK: - SF Symbol 限定

/// 允许用户选的 SF Symbol (避免拼错)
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

    /// 显示名 (UI 提示用)
    var displayName: String {
        switch self {
        case .star: return Copy.Navigation.smartFolderIconStar
        case .heart: return Copy.Navigation.smartFolderIconHeart
        case .flame: return Copy.Navigation.smartFolderIconFlame
        case .leaf: return Copy.Navigation.smartFolderIconLeaf
        case .starCircle: return Copy.Navigation.smartFolderIconStarCircle
        case .heartCircle: return Copy.Navigation.smartFolderIconHeartCircle
        case .bookmark: return Copy.Navigation.smartFolderIconBookmark
        case .tag: return Copy.Navigation.smartFolderIconTag
        case .folder: return Copy.Navigation.smartFolderIconFolder
        case .photoStack: return Copy.Navigation.smartFolderIconPhotoStack
        case .sun: return Copy.Navigation.smartFolderIconSun
        case .moon: return Copy.Navigation.smartFolderIconMoon
        case .sparkle: return Copy.Navigation.smartFolderIconSparkle
        @unknown default: return Copy.Navigation.smartFolderIconStar
        }
    }
}
