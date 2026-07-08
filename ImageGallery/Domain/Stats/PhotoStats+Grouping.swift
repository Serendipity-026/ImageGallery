//
//  PhotoStats+Grouping.swift
//  ImageGallery
//
//  V6.156.4: 抽 智能文件夹+helper+日期分组 段 + struct DateGroup → 独立 file
//    - 段 7 (智能文件夹): smartFolderCount (active, P4.1.1 sidebar count helper)
//    - 段 8 (4 helper): 4 个纯函数 helper (active, V4.36.x 工具栏筛选按钮可独立单测单元)
//    - 段 9 (日期分组): groupByDate (active, V4.37.0 Photos.app 风格日期分段表头)
//    - struct DateGroup: V4.37.0 日期分组数据 (Photos.app 风格分段表头)
//    - 跟 V6.156.1 / V6.156.2 / V6.156.3 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 161 → 17 (-144 行, -89%)
//    - 业务 0 改动, 引用方 .smartFolderCount / .groupByDate / DateGroup 不变
//

import Foundation

extension PhotoStats {
    // MARK: - P4.1.1: 智能文件夹 sidebar count helper
    /// 算 smart folder 命中的 photo 数 (sidebar row 显示用)
    /// V6.59 (audit P2.1): 改 lazy.filter.count, 之前 filtered(...) 跑完整 pipeline + sort + 1000-元素数组 alloc
    ///   之前: 20 smart folders × 5000 photos = 100,000 ops/sidebar render
    ///   现在: lazy.count 不 alloc 中间数组, 不排序, 仅应用 smart folder 4 维 filter
    ///   4 个维度都 short-circuit (empty 时跳过), 大部分 sidebar render 不需要 full filter
    static func smartFolderCount(_ photos: [Photo], smartFolderFilter: FilterState) -> Int {
        // smartFolderFilter.empty (默认) → 所有 photo 命中, count == photos.count, O(n)
        guard smartFolderFilter.isActive else { return photos.count }
        return photos.lazy.filter { matchesSmartFolderFilter($0, filter: smartFolderFilter) }.count
    }

    /// V6.59: 单 photo 命中 smart folder filter 判定 (smartFolderCount 用)
    ///   跟 filtered() 的 smart folder 分支 (L196-201) 语义一致, 但抽出供 lazy 用
    ///   不应用其他维度 (folder/tag/searchText 等) — smart folder 仅这 4 维
    private static func matchesSmartFolderFilter(_ photo: Photo, filter: FilterState) -> Bool {
        // V6.59: !photo.isInTrash — smart folder 永远排除已删照片 (跟 toolbar filter 一致)
        guard !photo.isInTrash else { return false }
        // V6.59: 4 维 AND, 各自短 (empty 不调 helper)
        if !filter.folders.isEmpty {
            guard let fid = photo.folder?.id else { return false }
            guard filter.folders.contains(fid) else { return false }
        }
        if !filter.tags.isEmpty {
            guard photo.tags.contains(where: { filter.tags.contains($0.id) }) else { return false }
        }
        if !filter.shapes.isEmpty {
            // V6.59: Photo 没有 stored shape 字段, 派生自 width/height (跟 shapeFilter 一致)
            guard filter.shapes.contains(PhotoShape.from(width: photo.width, height: photo.height)) else { return false }
        }
        if filter.minRating > 0 {
            guard photo.rating >= filter.minRating else { return false }
        }
        return true
    }

    // MARK: - 4 个纯函数 helper（V4.36.x：工具栏筛选按钮的可独立单测单元）

    /// 文件夹多选：photo.folder.id 在 ids 集合内即过
    /// folder == nil 的照片不在任何 folder id 集合内 → 自动排除
    static func folderFilter(_ photos: [Photo], ids: Set<UUID>) -> [Photo] {
        photos.filter { photo in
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
            shapes.contains(PhotoShape.from(width: photo.width, height: photo.height))
        }
    }

    /// 评分筛选：photo.rating >= minRating 即过（"≥N 星"语义）
    /// 边界：等于 minRating 也算过
    static func ratingFilter(_ photos: [Photo], minRating: Int) -> [Photo] {
        photos.filter { $0.rating >= minRating }
    }

    // MARK: - 日期分组（V4.37.0：Photos.app 风格日期分段表头）

    /// V4.37.0: Photos.app 风格日期分组——按 importedAt 5+1 个 bucket
    ///   今天 / 昨天 / 本周 / 本月 / X 月 / X 年
    ///   bucket 选择优先级（先匹配先返回）：
    ///     1. 今天 (isDateInToday)
    ///     2. 昨天 (isDateInYesterday)
    ///     3. 本周 (date > now - 7days)
    ///     4. 本月 (same month as now)
    ///     5. X 月 (same year as now, different month)
    ///     6. X 年 (different year)
    ///   同 bucket 内按 importedAt 降序（最新照片在前）
    ///   返回按 sortKey 降序（最新 group 在前）
    static func groupByDate(_ photos: [Photo], now: Date = Date(), calendar: Calendar = .current) -> [DateGroup] {
        var groups: [String: [Photo]] = [:]
        var order: [String: (label: String, sortKey: Date)] = [:]

        for photo in photos {
            let date = photo.importedAt
            let (key, label, sortKey) = bucketKey(for: date, now: now, calendar: calendar)
            groups[key, default: []].append(photo)
            if order[key] == nil {
                order[key] = (label, sortKey)
            }
        }

        return groups
            .map { (key, photos) -> DateGroup in
    // access-scan: ignore force_unwrap Dictionary 安全索引 — 上文 L108-113 已 if order[key] == nil { order[key] = (label, sortKey) } 预填, 此处 L115 拿的 key 必然在 order 中 (groups 由同 order 字典 group 而来)
                let info = order[key]!
                return DateGroup(
                    id: key,
                    label: info.label,
                    sortKey: info.sortKey,
                    photos: photos.sorted { $0.importedAt > $1.importedAt }
                )
            }
            .sorted { $0.sortKey > $1.sortKey }
    }

    /// V4.37.0: 单张照片的 bucket 判定 — V6.37.1 label 走 Copy 让 zh-Hant/en 翻译
    /// V6.166.14 (P0 fix): 不调 calendar.isDateInToday/isDateInYesterday — 这 2 个用 Date() (real now)
    ///   不受 `now` 参数控制. 测试 fixedNow=2026-06-15 但跑测试时 real now=2026-07-06,
    ///   2026-06-15 不命中 real today/yesterday → fall through 到 year bucket, 测试 fail
    ///   修法: 自己比 today/yesterday (用 now 参数 + calendar granularity)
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
            // V6.166.14: 0-pad month (测试期望 "2026-04" 格式, 跟 ISO 8601 / Photos 真版月份段头对齐)
            return (String(format: "%04d-%02d", year, month), Copy.dateSectionMonthLabel(month), date)
        }
        // 6. 往年
        return ("\(year)", Copy.dateSectionYearLabel(year), date)
    }}

// MARK: - V4.37.0: 日期分组（Photos.app 风格分段表头）
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 [Photo] (SwiftData @Model 非 Sendable), 用 @unchecked escape hatch (V6.181 范式) — Photo 通过 modelContext 跨 thread 锁保护访问
struct DateGroup: Identifiable, @unchecked Sendable {
    let id: String          // 唯一 key (e.g. "today" / "2024-05")
    let label: String       // 显示标签 (e.g. "今天" / "5 月" / "2024 年")
    let sortKey: Date       // 排序键（最新组在前）
    let photos: [Photo]     // 该日期分组的照片（按 importedAt 降序）
}
