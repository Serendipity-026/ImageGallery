//
//  PhotoStats+Filter.swift
//  ImageGallery
//
//  综合筛选管线: folder/tag/sidebar/smart folder/search/sort.
//

import Foundation

extension PhotoStats {
    // MARK: - 综合筛选

    /// 网格与列表共用的 visiblePhotos 计算入口。
    /// 参数覆盖 sidebar filters, toolbar filters, smart folder, search text 和 sort option.
    static func filtered(
        _ photos: [Photo],
        folder: Folder?,
        tag: Tag?,
        searchText: String,
        sortOption: SortOption,
        filterUnfiled: Bool,
        filterDuplicates: Bool,
        filterRecent7Days: Bool,
        filterLargeFiles: Bool,
        filterInTrash: Bool,
        // 工具栏筛选按钮 5 维: 空集短路, 维度内 OR, 维度间 AND.
        selectedFolderIDs: Set<UUID> = [],
        selectedTagIDs: Set<UUID> = [],
        selectedTagMatchMode: TagMatchMode = .any,
        selectedShapes: Set<PhotoShape> = [],
        minRating: Int = 0,
        unratedOnly: Bool = false,
        selectedMediaKind: LibraryMediaKind? = nil,
        selectedMediaKinds: Set<LibraryMediaKind> = [],
        selectedColorLabel: String? = nil,
        selectedColorLabels: Set<String> = [],
        selectedSizeRange: MaterialSizeRange? = nil,
        selectedDocumentFormat: DocumentFormat? = nil,
        selectedDocumentFormats: Set<DocumentFormat> = [],
        importedFrom: Date? = nil,
        importedBefore: Date? = nil,
        // 智能文件夹 filter 跟工具栏 4 维使用相同匹配语义.
        smartFolderFilter: FilterState? = nil,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        metadataSearchTextByPhotoID: [UUID: String] = [:],
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:]
    ) -> [Photo] {
        // Every dimension below is an independent AND predicate, so it can be
        // evaluated in one pass instead of one full array traversal (plus one
        // intermediate allocation) per dimension. Duplicate detection stays a
        // separate stage because its group counts depend on the already
        // filtered candidate set.
        let cutoff = filterRecent7Days
            ? Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
            : nil

        // Leading dimensions must be applied before duplicate counting.
        let matchesLeading: (Photo) -> Bool = { photo in
            if let folder {
                if let albumIDs = albumIDsByPhotoID[photo.id] {
                    guard albumIDs.contains(folder.id) else { return false }
                } else {
                    guard photo.folder?.id == folder.id else { return false }
                }
            }
            if let tag {
                guard photo.tags.contains(where: { $0.id == tag.id }) else { return false }
            }
            if filterUnfiled {
                // '待整理' 不显示回收站内照片, 保持 sidebar 数字与列表内容一致.
                let isUnfiled = albumIDsByPhotoID[photo.id]?.isEmpty ?? (photo.folder == nil)
                guard isUnfiled, !photo.isInTrash else { return false }
            }
            return true
        }

        let hasLeadingDimension = folder != nil || tag != nil || filterUnfiled
        var result = hasLeadingDimension ? photos.filter(matchesLeading) : photos

        if filterDuplicates {
            // Duplicate counts are scoped to the already-filtered result.
            let hashCounts = Dictionary(grouping: result) { $0.fileHash }.mapValues { $0.count }
            result = result.filter { photo in
                guard let hash = photo.fileHash else { return false }
                return (hashCounts[hash] ?? 0) > 1
            }
        }

        // The trash dimension always applies, so this pass is unconditional.
        let matchesTrailing: (Photo) -> Bool = { photo in
            if let cutoff {
                let captured = metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
                guard captured > cutoff else { return false }
            }
            if filterLargeFiles, !(photo.fileSize > 5_000_000) { return false }
            if filterInTrash {
                guard photo.trashedAt != nil else { return false }
            } else {
                // 非回收站视图：永远排除已删项
                guard photo.trashedAt == nil else { return false }
            }
            // 工具栏筛选按钮 4 维: AND 串联, 空集短路.
            if !selectedFolderIDs.isEmpty,
               !Self.matchesFolderSelection(photo, ids: selectedFolderIDs, albumIDsByPhotoID: albumIDsByPhotoID) {
                return false
            }
            if !matchesTagSelection(photo, ids: selectedTagIDs, mode: selectedTagMatchMode) {
                return false
            }
            if !selectedShapes.isEmpty {
                guard let shape = PhotoShape.from(photo),
                      selectedShapes.contains(shape) else { return false }
            }
            if minRating > 0, photo.rating < minRating { return false }
            if unratedOnly, photo.rating != 0 { return false }
            if !matchesMediaDimensions(photo, kind: selectedMediaKind, color: selectedColorLabel) { return false }
            if !matchesColorLabels(photo, labels: selectedColorLabels) { return false }
            if !selectedMediaKinds.isEmpty, !(LibraryMediaKind.candidate(for: photo.fileURL).map { selectedMediaKinds.contains($0) } ?? false) { return false }
            if let selectedSizeRange, !selectedSizeRange.contains(photo.fileSize) { return false }
            if !matchesDocumentFormat(photo, format: selectedDocumentFormat, kinds: selectedMediaKinds) { return false }
            if !matchesDocumentFormats(photo, formats: selectedDocumentFormats, kinds: selectedMediaKinds) { return false }
            if let importedFrom, photo.importedAt < importedFrom { return false }
            if let importedBefore, photo.importedAt >= importedBefore { return false }
            // Smart folder filter 来自 sidebarSelection, 跟 toolbar filter 独立 AND 应用.
            // nil = no smart folder active; .empty (isActive=false) = 跳过 no-op.
            if let sff = smartFolderFilter, sff.isActive {
                if !sff.folders.isEmpty,
                   !Self.matchesFolderSelection(photo, ids: sff.folders, albumIDsByPhotoID: albumIDsByPhotoID) {
                    return false
                }
                if !matchesTagSelection(photo, ids: sff.tags, mode: sff.tagMatchMode) {
                    return false
                }
                if !sff.shapes.isEmpty {
                    guard let shape = PhotoShape.from(photo),
                          sff.shapes.contains(shape) else { return false }
                }
                if sff.minRating > 0, photo.rating < sff.minRating { return false }
                if sff.unratedOnly, photo.rating != 0 { return false }
                if !matchesMediaDimensions(photo, kind: sff.mediaKind, color: sff.colorLabel) { return false }
                if !matchesColorLabels(photo, labels: sff.colorLabels) { return false }
                if !sff.mediaKinds.isEmpty, !(LibraryMediaKind.candidate(for: photo.fileURL).map { sff.mediaKinds.contains($0) } ?? false) { return false }
                if let range = sff.sizeRange, !range.contains(photo.fileSize) { return false }
                if !matchesDocumentFormats(photo, formats: sff.documentFormats, kinds: sff.mediaKinds) { return false }
                if !sff.matchesImportDate(photo.importedAt) { return false }
            }
            return true
        }

        result = result.filter(matchesTrailing)
        result = PhotoSearch.filter(
            result,
            query: searchText,
            metadataByPhotoID: metadataByPhotoID,
            metadataSearchTextByPhotoID: metadataSearchTextByPhotoID,
            albumNamesByPhotoID: albumNamesByPhotoID
        )
        return sortOption.apply(to: result, metadataByPhotoID: metadataByPhotoID)
    }

    static func matchesMediaDimensions(_ photo: Photo, kind: LibraryMediaKind?, color: String?) -> Bool {
        if let kind, LibraryMediaKind.candidate(for: photo.fileURL) != kind { return false }
        if let color {
            if color == "none" { return photo.colorLabel == nil }
            return photo.colorLabel == color
        }
        return true
    }

    static func matchesTagSelection(_ photo: Photo, ids: Set<UUID>, mode: TagMatchMode) -> Bool {
        guard !ids.isEmpty else { return true }
        if mode == .any { return photo.tags.contains { ids.contains($0.id) } }
        return ids.isSubset(of: Set(photo.tags.map(\.id)))
    }

    static func matchesColorLabels(_ photo: Photo, labels: Set<String>) -> Bool {
        labels.isEmpty || labels.contains(photo.colorLabel ?? "none")
    }

    static func matchesDocumentFormat(_ photo: Photo, format: DocumentFormat?, kinds: Set<LibraryMediaKind>) -> Bool {
        matchesDocumentFormats(photo, formats: format.map { [$0] } ?? [], kinds: kinds)
    }

    static func matchesDocumentFormats(_ photo: Photo, formats: Set<DocumentFormat>, kinds: Set<LibraryMediaKind>) -> Bool {
        guard !formats.isEmpty else { return true }
        if kinds.count > 1, kinds.contains(.document), LibraryMediaKind.candidate(for: photo.fileURL) != .document {
            return true
        }
        return formats.contains { $0.matches(photo.fileURL) }
    }

    /// Folder selection semantics shared by the toolbar and smart-folder
    /// dimensions: membership comes from the album snapshot when present,
    /// otherwise from the photo's single folder relationship.
    private static func matchesFolderSelection(
        _ photo: Photo,
        ids: Set<UUID>,
        albumIDsByPhotoID: [UUID: Set<UUID>]
    ) -> Bool {
        if let albumIDs = albumIDsByPhotoID[photo.id] {
            return !albumIDs.isDisjoint(with: ids)
        }
        guard let fid = photo.folder?.id else { return false }
        return ids.contains(fid)
    }
}
