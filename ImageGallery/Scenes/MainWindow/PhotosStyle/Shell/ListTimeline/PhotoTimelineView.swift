//
//  PhotoTimelineView.swift
//  ImageGallery
//
//  Photos-style timeline presentation for the main window: year → month → thumbnails.
//

import SwiftUI

// MARK: - Timeline view

struct PhotoTimelineView: View {
    let photos: [Photo]
    let selection: SelectionState
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    /// Groups photos by year, then by month.
    private var groupedByYear: [(year: String, months: [(key: String, keyDate: Date, photos: [Photo])])] {
        let byMonth = Dictionary(grouping: photos) { photo in
            DateFormatters.monthKey.string(from: photo.importedAt)
        }
        let monthGroups: [(key: String, keyDate: Date, photos: [Photo])] = byMonth.compactMap { (key, photos) -> (String, Date, [Photo])? in
            guard let firstDate = photos.first?.importedAt else { return nil }
            return (key, firstDate, photos.sorted { $0.importedAt > $1.importedAt })
        }
        .sorted { $0.keyDate > $1.keyDate }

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
