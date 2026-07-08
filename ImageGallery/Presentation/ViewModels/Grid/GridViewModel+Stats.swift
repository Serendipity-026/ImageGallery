//
//  GridViewModel+Stats.swift
//  ImageGallery
//
//  V6.120.4: 抽状态栏 / 详情面板数据 5 var + cache 到独立 file
//    - selectedPhotosInVisible: V6.38.1 P0 perf cache, 12 处 caller
//    - selectedInVisibleCacheKey: private func 算 hash key
//    - trashedCount: V3.6 回收站 count
//    - libraryStats: V6.20.0 cache, V6.59 加 content fingerprint hash
//    - duplicateGroupCount: V3.6.15 重复图 group count
//    - representativePhoto: V5.56 DateGroup 代表图 (sidebar 折叠 / DateSectionHeader 用)
//    跟 V6.120.1/2/3 (+Properties/+Sidebar/+Selection/+Visible) 同范式
//    0 access control 调整 — 字段从 private 改 internal 跨 file 可见
//
//  关联字段 (主 file + extension):
//    - allPhotos (主 file @Query 缓存 L68)
//    - selection.selectedIDs / selection.selectedPhotos (SelectionState)
//    - visiblePhotos / cachedVisibleKey / visibleCacheValid (GridViewModel+Visible.swift)
//    - PhotoStats / PhotoStatsSnapshot.compute
//

import Foundation
import SwiftUI

extension GridViewModel {

    /// V6.169.8: 修 Swift "Extensions must not contain stored properties" 编译错
    ///   之前 3 stored cache 字段 (cachedSelectedInVisible / cachedSelectedInVisibleKey /
    ///   selectedInVisibleCacheValid) 错放在 extension, 全部搬回 GridViewModel.swift 主 file
    /// V6.38.1 (P0 perf): `selectedPhotosInVisible` cache
    ///   12 处 caller (selectedTotalSize computed + 11 user actions), 之前每次都 O(n) filter
    ///     - copyToPasteboard / shareSelectedURLs / rotateSelected / speakSelection
    ///     - batchDelete / batchMove / batchAddTag / batchRename / batchSetRating / batchExport
    ///     - performOnSelectedTrash
    ///   现在 cache 命中: O(1). key 复合 (selection.selectedIDs + visible cache key)
    ///     任一变化 → cache miss → 重算
    var selectedPhotosInVisible: [Photo] {
        let key = selectedInVisibleCacheKey()
        if selectedInVisibleCacheValid && key == cachedSelectedInVisibleKey {
            return cachedSelectedInVisible
        }
        let computed = selection.selectedPhotos(in: visiblePhotos)
        cachedSelectedInVisible = computed
        cachedSelectedInVisibleKey = key
        selectedInVisibleCacheValid = true
        return computed
    }

    /// V6.38.1: cache key — selectedIDs + visiblePhotos cache key 复合
    ///   selection.selectedIDs 变化 (用户操作) → cache miss
    ///   visiblePhotos 变化 (filter 变化) → cache miss (visibleCacheKey 变)
    private func selectedInVisibleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(selection.selectedIDs)
        hasher.combine(cachedVisibleKey)
        hasher.combine(visibleCacheValid)
        return hasher.finalize()
    }

    /// V3.6: 回收站视图 count + size
    var trashedCount: Int { PhotoStats.trashed(allPhotos).count }

    // V6.169.10: 修 Swift "Extensions must not contain stored properties" 编译错
    //   2 stored libraryStats cache 字段 (cachedLibraryStats / libraryStatsCacheKey) 全部搬回 GridViewModel.swift 主 file
    // V6.20.0 (code audit fix #6): libraryStats 缓存 — PhotoStatsSnapshot.compute 每次 body 重渲都重算
    //   @Query allPhotos 任何 SwiftData write (import/delete/tag/rating/drag-drop) 都触发 SidebarView body 重渲染
    //   之前 7-8 遍 O(n) (V6.19.2 P0 #11 优化前) 改 2 遍 (snapshot) 仍 per-render 重算 — 大库 + 频繁写入场景下卡顿
    // V6.59 (audit P2.5): cache key 加 photos.map(\.id) hash (跟 count XOR)
    //   之前 key 只看 count: trash/restore 不改 count 但改 trashedCount → sidebar stale
    //   现在 key 看 count + content fingerprint: 任何 photo insert/delete/edit 必失效
    private var libraryStatsCurrentKey: Int {
        allPhotos.count &* (allPhotos.reduce(0) { $0 &+ $1.id.hashValue })
    }
    var libraryStats: PhotoStatsSnapshot {
        let key = libraryStatsCurrentKey
        if let cached = cachedLibraryStats, libraryStatsCacheKey == key {
            return cached
        }
        let snapshot = PhotoStatsSnapshot.compute(allPhotos)
        cachedLibraryStats = snapshot
        libraryStatsCacheKey = key
        return snapshot
    }

    /// V3.6.15: 重复图 group / purgeable count / size
    /// V6.12: 用 allPhotos 替 visiblePhotos——sidebar 数字 (DuplicateCount 用 allPhotos)
    ///   跟 detail panel 数字 保持一致 (trashedCount 用 allPhotos 同 precedent)
    ///   之前 visiblePhotos 在 folder/search 激活时算, 跟 sidebar 对不上
    var duplicateGroupCount: Int { PhotoStats.duplicateGroups(in: allPhotos).count }


    // MARK: - V5.56 Key Photo——每日期组代表图

    /// V5.56: DateGroup 代表图 (每组 1 张)——sidebar 折叠 / DateSectionHeader 用
    /// 优先级 (从高到低):
    ///   1. group.photos.first 排除 trashed (避免代表图指向已删)
    ///   2. fallback 到 group.photos.first (即使全 trashed 也返回某张)
    ///   3. group.photos 为空 → nil
    /// 时间复杂度 O(n) (group 内 photos 数量, 实际 n ≤ 几十)
    /// group.photos 已按 importedAt 降序 (PhotoStats.groupByDate 实现)
    /// V6.11: 全 trashed 时返 nil——之前 fallback group.photos.first 返 trashed photo
    ///   DateSectionHeader 会显示灰缩略图, UX 差。返 nil 让 DateSectionHeader 走 text-only 分支
    func representativePhoto(for group: DateGroup) -> Photo? {
        return group.photos.first(where: { !$0.isInTrash })
    }

    // MARK: - V6.166.8: 状态栏 / 详情面板的格式化字符串 (computed)

    /// V6.166.8: 当前视图 subtitle — status bar 显示 "{visible.count} 张" 跟 selected count
    ///   测试期望 contains("0 张")
    /// V6.166.16 (P0 fix): filter active 时追加 " · 已筛选 (N)" 后缀 (Copy.statusFilteredSuffix)
    ///   之前 (bug): 永远只有 count, filter 状态无 UX 反馈
    ///   修复后: currentFilterState.isActive == true → 追加 " · 已筛选 (activeCount)"
    ///   跟 Photos 真版 status bar UX 对齐
    ///   测试: GridViewModelCacheTests.currentViewSubtitle_appendsFilterSuffixWhenFilterActive
    var currentViewSubtitle: String {
        let base = "\(visiblePhotos.count) 张"
        // V6.166.16: filter active 时拼 suffix, 0 重复 evaluate filterState (直接读 computed)
        let filter = core?.currentFilterState ?? FilterState()
        guard filter.isActive else { return base }
        return base + Copy.statusFilteredSuffix(filter.activeCount)
    }

    /// V6.166.8: 当前所有照片总大小 (格式化后) — status bar / library stats 显示
    ///   用 ByteCountFormatter — locale-agnostic (en "Zero KB" / zh-Hans "0 KB")
    ///   测试期望空库时 == ByteCountFormatter.string(fromByteCount: 0, countStyle: .file)
    var totalSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: PhotoStats.totalSize(allPhotos), countStyle: .file)
    }

    /// V6.166.8: 选中照片总字节数 (无格式化) — selectedTotalSize caller 用
    ///   0 caller 现状, 留作 ContentViewModel / 详情面板未来用
    var selectedTotalSize: Int64 {
        selectedPhotosInVisible.reduce(0) { $0 + $1.fileSize }
    }
}
