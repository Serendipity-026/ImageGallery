//
//  PhotoStats+Grouping.swift
//  ImageGallery
//
//  PhotoStats smart-folder helpers and date grouping.
//

import Foundation

extension PhotoStats {
    // MARK: - 智能文件夹 sidebar count helper
    /// 算 smart folder 命中的 photo 数 (sidebar row 显示用)
    /// Uses lazy filtering to avoid allocating or sorting a full filtered photo array.
    static func smartFolderCount(
        _ photos: [Photo],
        smartFolderFilter: FilterState,
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:]
    ) -> Int {
        // Match the library view even when no filter is active: items in the
        // recycle bin do not belong to a smart project's visible results.
        guard smartFolderFilter.isActive else { return photos.lazy.filter { !$0.isInTrash }.count }
        return photos.lazy.filter {
            matchesSmartFolderFilter(
                $0,
                filter: smartFolderFilter,
                albumIDs: albumIDsByPhotoID[$0.id]
            )
        }.count
    }

    /// 单 photo 命中 smart folder filter 判定。
    /// 仅应用 smart folder 的 folder/tag/shape/minRating 维度。
    private static func matchesSmartFolderFilter(
        _ photo: Photo,
        filter: FilterState,
        albumIDs: Set<UUID>?
    ) -> Bool {
        guard !photo.isInTrash else { return false }
        if !filter.folders.isEmpty {
            if let albumIDs {
                guard !albumIDs.isDisjoint(with: filter.folders) else { return false }
            } else {
                guard let fid = photo.folder?.id else { return false }
                guard filter.folders.contains(fid) else { return false }
            }
        }
        guard matchesTagSelection(photo, ids: filter.tags, mode: filter.tagMatchMode) else { return false }
        if !filter.shapes.isEmpty {
            guard let shape = PhotoShape.from(photo), filter.shapes.contains(shape) else { return false }
        }
        if filter.minRating > 0 {
            guard photo.rating >= filter.minRating else { return false }
        }
        if filter.unratedOnly, photo.rating != 0 { return false }
        guard matchesMediaDimensions(photo, kind: filter.mediaKind, color: filter.colorLabel) else { return false }
        guard matchesColorLabels(photo, labels: filter.colorLabels) else { return false }
        if !filter.mediaKinds.isEmpty, !(LibraryMediaKind.candidate(for: photo.fileURL).map { filter.mediaKinds.contains($0) } ?? false) { return false }
        if let range = filter.sizeRange, !range.contains(photo.fileSize) { return false }
        guard matchesDocumentFormats(photo, formats: filter.documentFormats, kinds: filter.mediaKinds) else { return false }
        guard filter.matchesImportDate(photo.importedAt) else { return false }
        return true
    }

    // MARK: - 4 个纯函数 helper

    /// 文件夹多选：photo.folder.id 在 ids 集合内即过
    /// folder == nil 的照片不在任何 folder id 集合内 → 自动排除
    static func folderFilter(
        _ photos: [Photo],
        ids: Set<UUID>,
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:]
    ) -> [Photo] {
        photos.filter { photo in
            if let albumIDs = albumIDsByPhotoID[photo.id] {
                return !albumIDs.isDisjoint(with: ids)
            }
            guard let fid = photo.folder?.id else { return false }
            return ids.contains(fid)
        }
    }

    /// 标签多选：photo 含任一 ids 内的 tag 即过（OR 语义）
    /// 无 tag 的照片不命中任何 tag id → 自动排除
    static func tagFilter(_ photos: [Photo], ids: Set<UUID>) -> [Photo] {
        photos.filter { photo in
            photo.tags.contains { ids.contains($0.id) }
        }
    }

    /// 形状多选：photo 形状在 shapes 集合内即过
    /// 形状从 width/height 派生（PhotoShape.from；等号归 square）
    static func shapeFilter(_ photos: [Photo], shapes: Set<PhotoShape>) -> [Photo] {
        photos.filter { photo in
            guard let shape = PhotoShape.from(photo) else { return false }
            return shapes.contains(shape)
        }
    }

    /// 评分筛选：photo.rating >= minRating 即过（"≥N 星"语义）
    /// 边界：等于 minRating 也算过
    static func ratingFilter(_ photos: [Photo], minRating: Int) -> [Photo] {
        photos.filter { $0.rating >= minRating }
    }

    // MARK: - 日期分组

    /// Photos.app 风格日期分组，按有效拍摄时间 5+1 个 bucket。
    ///   今天 / 昨天 / 本周 / 本月 / X 月 / X 年
    ///   bucket 选择优先级（先匹配先返回）：
    ///     1. 今天 (isDateInToday)
    ///     2. 昨天 (isDateInYesterday)
    ///     3. 本周 (date > now - 7days)
    ///     4. 本月 (same month as now)
    ///     5. X 月 (same year as now, different month)
    ///     6. X 年 (different year)
    ///   同 bucket 内按有效拍摄时间降序（最新照片在前）
    ///   返回按 sortKey 降序（最新 group 在前）
    static func groupByDate(
        _ photos: [Photo],
        now: Date = Date(),
        calendar: Calendar = .current,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    ) -> [DateGroup] {
        var groups: [String: [Photo]] = [:]
        var order: [String: (label: String, sortKey: Date)] = [:]

        for photo in photos {
            let date = metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
            let (key, label, sortKey) = bucketKey(for: date, now: now, calendar: calendar)
            groups[key, default: []].append(photo)
            if order[key] == nil {
                order[key] = (label, sortKey)
            }
        }

        return groups
            .compactMap { key, photos -> DateGroup? in
                // Every key is normally inserted above. Keep the grouping
                // pipeline tolerant of malformed data rather than turning an
                // unexpected dictionary mismatch into a UI crash.
                guard let info = order[key] else { return nil }
                return DateGroup(
                    id: key,
                    label: info.label,
                    sortKey: info.sortKey,
                    photos: photos.sorted {
                        (metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt)
                            > (metadataByPhotoID[$1.id]?.capturedAt ?? $1.importedAt)
                    }
                )
            }
            .sorted { $0.sortKey > $1.sortKey }
    }

    /// 单张照片的 bucket 判定。Today/yesterday are computed from the injected
    /// `now` parameter instead of Date() so tests can use deterministic time.
    private static func bucketKey(for date: Date, now: Date, calendar: Calendar) -> (key: String, label: String, sortKey: Date) {
        // 1. today: date 跟 now 同 era/year/month/day
        if calendar.isDate(date, equalTo: now, toGranularity: .day) {
            return ("today", Copy.dateSectionToday, now)
        }
        // 2. yesterday: now - 1 day 同 date
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, equalTo: yesterday, toGranularity: .day) {
            return ("yesterday", Copy.dateSectionYesterday, yesterday)
        }
        // 3. 本周（7 天内但不是今天/昨天）
        if let weekAgo = calendar.date(byAdding: .day, value: -7, to: now), date > weekAgo {
            return ("thisWeek", Copy.dateSectionThisWeek, date)
        }
        // 4. 本月（同月但不在 7 天内）
        if calendar.isDate(date, equalTo: now, toGranularity: .month) {
            return ("thisMonth", Copy.dateSectionThisMonth, date)
        }
        // 5. 当前年内其他月
        let year = calendar.component(.year, from: date)
        let currentYear = calendar.component(.year, from: now)
        if year == currentYear {
            let month = calendar.component(.month, from: date)
            // 0-pad month to keep keys ISO-like and stable.
            return (String(format: "%04d-%02d", year, month), Copy.dateSectionMonthLabel(month), date)
        }
        // 6. 往年
        return ("\(year)", Copy.dateSectionYearLabel(year), date)
    }}

// MARK: - 日期分组
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 [Photo] (SwiftData @Model 非 Sendable), DateGroup 仅在主 model context 生命周期内传递
struct DateGroup: Identifiable, @unchecked Sendable {
    let id: String          // 唯一 key (e.g. "today" / "2024-05")
    let label: String       // 显示标签 (e.g. "今天" / "5 月" / "2024 年")
    let sortKey: Date       // 排序键（最新组在前）
    let photos: [Photo]     // 该日期分组的照片（按 importedAt 降序）
}
