//
//  PhotoTimelineView.swift
//  ImageGallery
//
//  Photos-style timeline presentation for the main window: year → month → thumbnails.
//

import SwiftUI

// MARK: - 时间线视图（V3.5.20 Photos.app 风格：年 → 月 二级分组）

struct PhotoTimelineView: View {
    let photos: [Photo]
    // V3.6.52: 2 let (selectedIDs/singleSelectedID) 合并为 1 SelectionState
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    /// 按"年 → 月"二级分组
    /// 结构：[(year: String, months: [(monthKey: String, monthDate: Date, photos: [Photo])])]
    private var groupedByYear: [(year: String, months: [(key: String, keyDate: Date, photos: [Photo])])] {
        // 第一步：按"年-月"分组 — V6.188.2: 改用 DateFormatters.monthKey static let cache
        let byMonth = Dictionary(grouping: photos) { photo in
            DateFormatters.monthKey.string(from: photo.importedAt)
        }
        let monthGroups: [(key: String, keyDate: Date, photos: [Photo])] = byMonth.compactMap { (key, photos) -> (String, Date, [Photo])? in
            guard let firstDate = photos.first?.importedAt else { return nil }
            return (key, firstDate, photos.sorted { $0.importedAt > $1.importedAt })
        }
        .sorted { $0.keyDate > $1.keyDate }

        // 第二步：按年聚合月组
        let byYear = Dictionary(grouping: monthGroups) { item in
            String(item.key.prefix(4))  // "2024-05" → "2024"
        }
        return byYear
            .map { (year, months) in
                (year: year, months: months.sorted { $0.keyDate > $1.keyDate })
            }
            .sorted { $0.year > $1.year }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.xxl) {
                ForEach(groupedByYear, id: \.year) { yearGroup in
                    TimelineYearSection(
                        year: yearGroup.year,
                        months: yearGroup.months,
                        selection: selection,
                        onTap: onTap,
                        onDoubleTap: onDoubleTap
                    )
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.xl)
        }
        .background(Surface.canvas)
    }
}
