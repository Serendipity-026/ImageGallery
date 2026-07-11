//
//  TimelineYearSection.swift
//  ImageGallery
//
//  Year section for the main-window timeline presentation.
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
