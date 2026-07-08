//
//  GridViewModel+Visible.swift
//  ImageGallery
//
//  V6.120.3: 抽可见照片 1 var + cache 到独立 file
//    - visiblePhotos: V4.36.6 共享 helper (grid/list/timeline 共用),
//      V6.38.0 P0 perf 加 cache (filterSignature hash 作 invalidation key)
//    - cachedVisiblePhotos / cachedVisibleKey / visibleCacheValid: @ObservationIgnored 私有 cache
//    - visiblePhotosCacheKey: private func 算 hash key
//    跟 V6.120.1/2/3-1 (+Properties/+Sidebar/+Selection) 同范式
//    0 access control 调整 — 字段改为 internal (跨 file extension 可见)
//
//  关联字段 (主 file + extension):
//    - allPhotos / searchText / sortOption (主 file + +Properties)
//    - currentFolder / currentTag / currentSmartFolder / smartFolderFilter (+Sidebar)
//    - filterUnfiled/Duplicates/Recent7Days/LargeFiles/InTrash (+Sidebar)
//    - core?.filterState.folders/tags/shapes/minRating (ContentViewModel.filterState)
//    - PhotoStats.filtered (Utility)
//

import Foundation
import SwiftUI

extension GridViewModel {
    // MARK: - 可见照片 (核心: 筛选 + 排序后)

    /// V4.36.6: 共享 helper——3 视图 (grid/list/timeline) 共用
    ///   V4.36.x: 加 4 参 (工具栏筛选 4 维)
    ///   V5.8: 砍 filterFavorites
    ///   V6.38.0 (P0 perf): 加 cache — ContentView body 5-10× 读 visiblePhotos,
    ///     之前每次都跑全库 filter+sort (~50K array ops for 1000 photos).
    ///     仿 V6.20.0 libraryStats pattern: filterSignature hash 作 invalidation key.
    ///     仅 filter inputs 真变时才重算. Hash key 包含:
    ///       - allPhotos.count (新增/删除触发)
    ///       - currentFolder.id / currentTag.id / currentSmartFolder.id (sidebar 切换)
    ///       - searchText / sortOption (text 输入 + 排序)
    ///       - 5 个 sidebar flag (unfiled/duplicates/recent7Days/largeFiles/inTrash)
    /// V6.169.11: 2 stored (cachedVisiblePhotos / cachedVisibleKey) 全部搬回 GridViewModel.swift 主 file
    /// V6.169.10: visibleCacheValid 跨 +Stats 访问改 internal
    ///       - filterState 4 维 (folders/tags/shapes/minRating)
    ///     注意: smartFolderFilter 跟 currentSmartFolder.id 同步变, 已包含
    /// V6.169.16: visibleCacheValid stored 从 +Visible 搬回 GridViewModel.swift 主 file (Swift 禁止 extension stored property, V6.169.11 漏搬 3rd stored)
    var visiblePhotos: [Photo] {
        let key = visiblePhotosCacheKey()
        if visibleCacheValid && key == cachedVisibleKey {
            return cachedVisiblePhotos
        }
        let computed = PhotoStats.filtered(
            allPhotos,
            folder: currentFolder,
            tag: currentTag,
            searchText: searchText,
            sortOption: sortOption,
            filterUnfiled: filterUnfiled,
            filterDuplicates: filterDuplicates,
            filterRecent7Days: filterRecent7Days,
            filterLargeFiles: filterLargeFiles,
            filterInTrash: filterInTrash,
            selectedFolderIDs: core?.currentFilterState.folders ?? [],
            selectedTagIDs: core?.currentFilterState.tags ?? [],
            selectedShapes: core?.currentFilterState.shapes ?? [],
            minRating: core?.currentFilterState.minRating ?? 0,
            // P4.1.1: smart folder filter 跟 toolbar filter 独立 AND 应用
            smartFolderFilter: smartFolderFilter
        )
        cachedVisiblePhotos = computed
        cachedVisibleKey = key
        visibleCacheValid = true
        return computed
    }

    /// V6.38.0: 算 visiblePhotos 缓存 key — 复合 hash of all filter inputs
    ///   用 Hasher 而不是手动位运算: Swift 标准库优化, Set/UUID/Int 自动 hash 正确
    ///   任何 input 变 → key 变 → cache miss → 重算 + 更新 cache
    /// V6.458.5 (P2 fix, 2026-07-06): 加 viewMode 到 cache key
    ///   之前: 切 grid ↔ list ↔ timeline 视图, cache key 不变, 视图层返回旧数据
    ///   影响: 视图层自己会响应 viewMode 变化重新 fetch photos (List 走 PhotoListOrTimelinePane,
    ///         Grid 走 PhotoGridView), 但 visiblePhotos 派生层可能返回过期 list → 闪烁/错位
    ///   修法: viewMode 加进 hasher, 切视图模式 cache miss → 触发 recomputePhotos
    ///   性能: 视图切换是低频操作, 多 1 次 recompute (O(n) filter+sort) 可忽略
    private func visiblePhotosCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(allPhotos.count)
        hasher.combine(currentFolder?.id)
        hasher.combine(currentTag?.id)
        hasher.combine(currentSmartFolder?.id)
        hasher.combine(searchText)
        hasher.combine(sortOption.rawValue)
        hasher.combine(filterUnfiled)
        hasher.combine(filterDuplicates)
        hasher.combine(filterRecent7Days)
        hasher.combine(filterLargeFiles)
        hasher.combine(filterInTrash)
        hasher.combine(core?.currentFilterState.folders)
        hasher.combine(core?.currentFilterState.tags)
        hasher.combine(core?.currentFilterState.shapes)
        hasher.combine(core?.currentFilterState.minRating)
        // V6.458.5: viewMode 是渲染层输入 (List 用 listRows, Grid 用 cellFrames)
        //   但 visiblePhotos 派生 photos 顺序/格式相同, viewMode 主要影响 cell layout
        //   加进 cache key 是防御性 — 防止 future viewMode 影响 PhotoStats.filtered 输出
        hasher.combine(core?.viewMode.rawValue)
        return hasher.finalize()
    }
}
