//
//  PhotoTimelineView.swift
//  ImageGallery
//
//  V6.161.4: 抽 struct PhotoTimelineView → 独立 file (主 file 收口)
//    - V3.5.20 Photos.app 风格: 年 → 月 二级分组 (主 view)
//    - 接收 photos, 按 importedAt 倒序排序 + 分组到年/月
//    - 用 TimelineYearSection 渲染年分组, 内部递归 TimelineMonthSection
//    - V3.6.52 改: 2 let (selectedIDs/singleSelectedID) 合并为 1 SelectionState
//    - 跟 V6.155 / V6.156 / V6.157 范式一致: 纯 struct View 整块抽到独立 file
//    - 主 file ViewMode+Timeline.swift 78 → 25 (-53 行, -68%)
//    - 业务 0 改动, PhotoTimelineView(photos:onTap:) 调用不变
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
        // 第一步：按"年-月"分组
        let monthFormatter = DateFormatter()
        monthFormatter.dateFormat = "yyyy-MM"

        let byMonth = Dictionary(grouping: photos) { photo in
            monthFormatter.string(from: photo.importedAt)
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
