//
//  TimelineYearSection.swift
//  ImageGallery
//
//  Year section for the main-window timeline presentation.
//

import SwiftUI

// MARK: - Year section

struct TimelineYearSection: View {
    let yearGroup: PhotoTimelineYearGroup
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                Text(Copy.yearLabel(yearGroup.year))
                    .font(Typography.yearTitle)
                Text(Copy.totalCount(yearGroup.totalCount))
                    .font(Typography.body)
                    .foregroundStyle(.secondary)
            }

            ForEach(yearGroup.months) { month in
                TimelineMonthSection(
                    month: month,
                    selection: selection,
                    onTap: onTap,
                    onDoubleTap: onDoubleTap
                )
            }
        }
    }
}
