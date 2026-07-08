//
//  PhotoStats+Filter.swift
//  ImageGallery
//
//  V6.156.3: 抽 综合筛选 段 → 独立 file
//    - 段 6 (综合筛选): V4.36.6 Grid/List/Timeline 三视图共用 (active, 89 行最大段)
//      - 多个 folder/tag/shape/rating filter helper + groupByDate 段头
//      - smartFolderCount + filtered 综合管线
//    - 跟 V6.156.1 / V6.156.2 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 250 → 161 (-89 行, -36%)
//    - 业务 0 改动, 引用方 PhotoStats.filtered / .folderFilter / .tagFilter 等不变
//

import Foundation

extension PhotoStats {
    // MARK: - 综合筛选（V4.36.6：Grid/List/Timeline 三视图共用）

    /// V4.36.6: 抽 PhotoGridView.recomputePhotos 逻辑到 static helper
    ///   旧版逻辑在 PhotoGridView 内联——List/Timeline 视图无法复用, 切换视图模式不生效
    ///   新版 3 视图 (grid/list/timeline) 都通过此函数计算 visiblePhotos
    ///   11 个参数覆盖 sidebar 全部 filter inputs + searchText + sortOption
    ///   V4.36.x: 加 4 个工具栏筛选 popover 维度（folder multi / tag multi / shape / rating）
    static func filtered(
        _ photos: [Photo],
        folder: Folder?,
        tag: Tag?,
        searchText: String,
        sortOption: SortOption,
        // V5.8: 砍 filterFavorites 参数——V5.7 砍 .favorites 侧边栏后 dead
        filterUnfiled: Bool,
        filterDuplicates: Bool,
        filterRecent7Days: Bool,
        filterLargeFiles: Bool,
        filterInTrash: Bool,
        // V4.36.x: 工具栏筛选按钮 4 维（空集短路；维度内 OR；维度间 AND）
        selectedFolderIDs: Set<UUID> = [],
        selectedTagIDs: Set<UUID> = [],
        selectedShapes: Set<PhotoShape> = [],
        minRating: Int = 0,
        // P4.1.1: 智能文件夹 filter — 跟工具栏 4 维同 pattern
        smartFolderFilter: FilterState? = nil
    ) -> [Photo] {
        var result = photos

        if let folder {
            result = result.filter { $0.folder?.id == folder.id }
        }
        if let tag {
            result = result.filter { photo in photo.tags.contains { $0.id == tag.id } }
        }
        // V5.8: 砍 filterFavorites 分支——dead
        if filterUnfiled {
            // V6.11: 加 !isInTrash——sidebar '待整理' 视图不该出现已 trash 照片
            //   P3-8: PhotoStats.unfiled 纯函数 (V3.6.1) 已删, 此处 inline filter 跟原函数一致
            //   之前: trash 1 张无 folder 的照片 → '待整理' 仍显示, 跟 sidebar 数字对不上
            result = result.filter { $0.folder == nil && !$0.isInTrash }
        }
        if filterDuplicates {
            // V6.12: 用 result 而非 photos 算 hashCounts——sidebar 数字 跟 视图数字 一致
            //   V6.11 C6+C7 教训: PhotoStats 纯函数 跟 PhotoStats.filtered 语义对齐
            //   之前用 photos (input) 算 hashCounts 会让 hash 数包含上游已过滤掉的照片
            //   → 视图显示 0 但 sidebar (也用 photos 全集) 显示 N, 不一致
            let hashCounts = Dictionary(grouping: result) { $0.fileHash }.mapValues { $0.count }
            result = result.filter { photo in
                guard let hash = photo.fileHash else { return false }
                return (hashCounts[hash] ?? 0) > 1
            }
        }
        // V2: 最近 7 天
        if filterRecent7Days {
            let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            result = result.filter { $0.importedAt > cutoff }
        }
        // V2: 大图 > 5MB
        if filterLargeFiles {
            result = result.filter { $0.fileSize > 5_000_000 }
        }
        // V3.6: 回收站筛选
        if filterInTrash {
            result = result.filter { $0.trashedAt != nil }
        } else {
            // 非回收站视图：永远排除已删项
            result = result.filter { $0.trashedAt == nil }
        }
        // V4.36.x: 工具栏筛选按钮 4 维（AND 串联；空集短路）
        if !selectedFolderIDs.isEmpty { result = folderFilter(result, ids: selectedFolderIDs) }
        if !selectedTagIDs.isEmpty { result = tagFilter(result, ids: selectedTagIDs) }
        if !selectedShapes.isEmpty { result = shapeFilter(result, shapes: selectedShapes) }
        if minRating > 0 { result = ratingFilter(result, minRating: minRating) }
        // P4.1.1: 智能文件夹 filter — 跟工具栏 4 维同 pattern (复用 helper, 维度间 AND)
        //   smart folder filter 是 sidebarSelection 强制的, 跟 toolbar filter 独立 AND 应用
        //   nil = no smart folder active; .empty (isActive=false) = 跳过 no-op
        if let sff = smartFolderFilter, sff.isActive {
            if !sff.folders.isEmpty { result = folderFilter(result, ids: sff.folders) }
            if !sff.tags.isEmpty { result = tagFilter(result, ids: sff.tags) }
            if !sff.shapes.isEmpty { result = shapeFilter(result, shapes: sff.shapes) }
            if sff.minRating > 0 { result = ratingFilter(result, minRating: sff.minRating) }
        }
        // V3.6.3: 用 PhotoSearch 纯函数（含 folder.name 匹配）
        result = PhotoSearch.filter(result, query: searchText)
        // 排序
        return sortOption.apply(to: result)
    }
}
