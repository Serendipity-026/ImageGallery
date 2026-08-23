//
//  PhotoStats+Filter.swift
//  ImageGallery
//
//  综合筛选管线: folder/tag/sidebar/smart folder/search/sort.
//

import Foundation

extension PhotoStats {
    // MARK: - 综合筛选

    /// Grid/List/Timeline 视图共用的 visiblePhotos 计算入口。
    /// 参数覆盖 sidebar filters, toolbar filters, smart folder, search text 和 sort option.
    static func filtered(
        _ photos: [Photo],
        folder: Folder?,
        tag: Tag?,
        searchText: String,
        sortOption: SortOption,
        filterUnfiled: Bool,
        filterFavorites: Bool = false,
        filterDuplicates: Bool,
        filterRecent7Days: Bool,
        filterLargeFiles: Bool,
        filterInTrash: Bool,
        // 工具栏筛选按钮 5 维: 空集短路, 维度内 OR, 维度间 AND.
        selectedFolderIDs: Set<UUID> = [],
        selectedTagIDs: Set<UUID> = [],
        selectedShapes: Set<PhotoShape> = [],
        minRating: Int = 0,
        favoritesOnly: Bool = false,
        // 智能文件夹 filter 跟工具栏 4 维使用相同匹配语义.
        smartFolderFilter: FilterState? = nil,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        metadataSearchTextByPhotoID: [UUID: String] = [:],
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:]
    ) -> [Photo] {
        var result = photos

        if let folder {
            result = result.filter {
                albumIDsByPhotoID[$0.id]?.contains(folder.id) ?? ($0.folder?.id == folder.id)
            }
        }
        if let tag {
            result = result.filter { photo in photo.tags.contains { $0.id == tag.id } }
        }
        if filterUnfiled {
            // '待整理' 不显示回收站内照片, 保持 sidebar 数字与列表内容一致.
            result = result.filter {
                (albumIDsByPhotoID[$0.id]?.isEmpty ?? ($0.folder == nil)) && !$0.isInTrash
            }
        }
        if filterFavorites {
            result = favoriteFilter(result)
        }
        if filterDuplicates {
            // Duplicate counts are scoped to the already-filtered result.
            let hashCounts = Dictionary(grouping: result) { $0.fileHash }.mapValues { $0.count }
            result = result.filter { photo in
                guard let hash = photo.fileHash else { return false }
                return (hashCounts[hash] ?? 0) > 1
            }
        }
        if filterRecent7Days {
            let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            result = result.filter {
                (metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt) > cutoff
            }
        }
        if filterLargeFiles {
            result = result.filter { $0.fileSize > 5_000_000 }
        }
        if filterInTrash {
            result = result.filter { $0.trashedAt != nil }
        } else {
            // 非回收站视图：永远排除已删项
            result = result.filter { $0.trashedAt == nil }
        }
        // 工具栏筛选按钮 4 维: AND 串联, 空集短路.
        if !selectedFolderIDs.isEmpty {
            result = folderFilter(result, ids: selectedFolderIDs, albumIDsByPhotoID: albumIDsByPhotoID)
        }
        if !selectedTagIDs.isEmpty { result = tagFilter(result, ids: selectedTagIDs) }
        if !selectedShapes.isEmpty { result = shapeFilter(result, shapes: selectedShapes) }
        if minRating > 0 { result = ratingFilter(result, minRating: minRating) }
        if favoritesOnly { result = favoriteFilter(result) }
        // Smart folder filter 来自 sidebarSelection, 跟 toolbar filter 独立 AND 应用.
        // nil = no smart folder active; .empty (isActive=false) = 跳过 no-op.
        if let sff = smartFolderFilter, sff.isActive {
            if !sff.folders.isEmpty {
                result = folderFilter(result, ids: sff.folders, albumIDsByPhotoID: albumIDsByPhotoID)
            }
            if !sff.tags.isEmpty { result = tagFilter(result, ids: sff.tags) }
            if !sff.shapes.isEmpty { result = shapeFilter(result, shapes: sff.shapes) }
            if sff.minRating > 0 { result = ratingFilter(result, minRating: sff.minRating) }
            if sff.favoritesOnly { result = favoriteFilter(result) }
        }
        result = PhotoSearch.filter(
            result,
            query: searchText,
            metadataByPhotoID: metadataByPhotoID,
            metadataSearchTextByPhotoID: metadataSearchTextByPhotoID,
            albumNamesByPhotoID: albumNamesByPhotoID
        )
        return sortOption.apply(to: result, metadataByPhotoID: metadataByPhotoID)
    }
}
