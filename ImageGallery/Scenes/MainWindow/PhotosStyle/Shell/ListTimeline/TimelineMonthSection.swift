//
//  TimelineMonthSection.swift
//  ImageGallery
//
//  Month section for the main-window timeline presentation.
//

import SwiftUI

// MARK: - Month section

struct TimelineMonthSection: View {
    let month: PhotoTimelineMonthGroup
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(alignment: .firstTextBaseline) {
                Text(formatMonth(month.key))
                    .font(Typography.headline.weight(.semibold))
                Spacer()
                Text(Copy.totalCount(month.totalCount))
                    .font(Typography.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(month.days) { day in
                TimelineDaySection(
                    title: formatDay(day.keyDate),
                    photos: day.photos,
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

    private func formatDay(_ date: Date) -> String {
        DateFormatters.captionSameYear.string(from: date)
    }
}
