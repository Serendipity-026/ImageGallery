//
//  ViewMode+TimelineYearSection.swift
//  ImageGallery
//
//  V6.161.3: 抽 struct TimelineYearSection → 独立 file
//    - V3.5.20 新增: Photos.app 风格的年分组
//    - 渲染年分组: 年份大标签 (40pt semibold) + 12 个 TimelineMonthSection 纵向堆叠
//      private helper formatMonth 把 "yyyy-MM" → "May 2024" 月份标签
//    - 跟 V6.161.1 / V6.161.2 范式一致: 纯 struct View 整块抽到独立 file
//    - 主 file 120 → 78 (-42 行, -35%)
//    - 业务 0 改动, TimelineYearSection(year:months:onTap:) 调用不变
//

import SwiftUI

// MARK: - 年 Section（V3.5.20 新增：Photos.app 风格的年分组）

struct TimelineYearSection: View {
    let year: String
    let months: [(key: String, keyDate: Date, photos: [Photo])]
    // V3.6.52: 2 let → 1 SelectionState
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    private var totalCount: Int { months.reduce(0) { $0 + $1.photos.count } }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            // 年 header（大号 rounded 字体，Photos.app 风格）
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text(Copy.yearLabel(year))
                    .font(Typography.yearTitle)
                Text(Copy.totalCount(totalCount))
                    .font(Typography.body)
                    .foregroundStyle(.secondary)
            }

            // 月份子 section
            ForEach(months, id: \.key) { month in
                TimelineMonthSection(
                    title: formatMonth(month.key),
                    photos: month.photos,
                    selection: selection,
                    onTap: onTap,
                    onDoubleTap: onDoubleTap
                )
            }
        }
    }

    private func formatMonth(_ key: String) -> String {
        let parts = key.split(separator: "-")
        guard parts.count == 2, let month = Int(parts[1]) else { return key }
        return Copy.dateSectionMonthLabel(month)
    }
}
