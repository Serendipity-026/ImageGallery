//
//  GridViewModel+Selection.swift
//  ImageGallery
//
//  V6.120.3: 抽选中派生 5 var + cache 到独立 file
//    - resolvedSingle: V3.6.52 photo + index 一次扫描, V6.38.2 cache
//    - singleSelectedPhoto / currentIndex / canPrev / canNext: 4 派生
//    - isMultiSelect: selection.isMultiSelect 透传
//    跟 V6.120.1/2 (+Properties/+Sidebar) 同范式 — 跨 file extension, 0 access control 调整
//
//  关联字段 (主 file + extension):
//    - selection.singleSelectedID (SelectionState)
//    - visiblePhotos (GridViewModel+Visible.swift 同 module 可见)
//    - cachedVisibleKey / visibleCacheValid (GridViewModel+Visible.swift 私有 cache 字段)
//    - selection.isMultiSelect
//

import Foundation
import SwiftUI

extension GridViewModel {
    /// V3.6.52: 3 个 O(n) lookup 合并——photo + index 一次扫描
    /// V6.38.2 (P0 perf): 加 cache — singleSelectedPhoto/currentIndex/canPrev/canNext 每次 body 各调一次
    ///   之前每次 resolvedSingle = O(n) firstIndex lookup; 一次 body 调 4 次 = 4× O(n) = 4000 ops (1000 photos)
    ///   现在 cache hit: O(1) tuple return
    @ObservationIgnored private var cachedResolvedSingle: (photo: Photo, visibleIndex: Int)? = nil
    @ObservationIgnored private var cachedResolvedSingleKey: Int = 0
    @ObservationIgnored private var resolvedSingleCacheValid: Bool = false
    var resolvedSingle: (photo: Photo, visibleIndex: Int)? {
        let key = resolvedSingleCacheKey()
        if resolvedSingleCacheValid && key == cachedResolvedSingleKey {
            return cachedResolvedSingle
        }
        guard let id = selection.singleSelectedID,
              let idx = visiblePhotos.firstIndex(where: { $0.id == id }) else {
            cachedResolvedSingle = nil
            cachedResolvedSingleKey = key
            resolvedSingleCacheValid = true
            return nil
        }
        let result = (visiblePhotos[idx], idx)
        cachedResolvedSingle = result
        cachedResolvedSingleKey = key
        resolvedSingleCacheValid = true
        return result
    }

    /// V6.38.2: cache key — singleSelectedID + visiblePhotos cache key 复合
    ///   singleSelectedID 变化 (单选切换) → cache miss
    ///   visiblePhotos 变化 (filter) → cache miss (visibleCacheKey 变)
    private func resolvedSingleCacheKey() -> Int {
        var hasher = Hasher()
        hasher.combine(selection.singleSelectedID)
        hasher.combine(cachedVisibleKey)
        hasher.combine(visibleCacheValid)
        return hasher.finalize()
    }

    var singleSelectedPhoto: Photo? { resolvedSingle?.photo }
    var currentIndex: Int { (resolvedSingle?.visibleIndex ?? -1) + 1 }
    var canPrev: Bool { currentIndex > 1 }
    var canNext: Bool { currentIndex > 0 && currentIndex < visiblePhotos.count }
    var isMultiSelect: Bool { selection.isMultiSelect }
}
