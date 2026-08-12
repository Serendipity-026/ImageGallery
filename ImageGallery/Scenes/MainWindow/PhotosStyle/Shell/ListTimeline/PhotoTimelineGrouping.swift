import Foundation

struct PhotoTimelineYearGroup: Identifiable {
    let year: String
    let months: [PhotoTimelineMonthGroup]

    var id: String { year }
    var totalCount: Int { months.reduce(0) { $0 + $1.totalCount } }
}

struct PhotoTimelineMonthGroup: Identifiable {
    let key: String
    let keyDate: Date
    let days: [PhotoTimelineDayGroup]

    var id: String { key }
    var totalCount: Int { days.reduce(0) { $0 + $1.photos.count } }
}

struct PhotoTimelineDayGroup: Identifiable {
    let key: String
    let keyDate: Date
    let photos: [Photo]

    var id: String { key }
}

enum PhotoTimelineGrouping {
    static func makeYearGroups(
        from photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:]
    ) -> [PhotoTimelineYearGroup] {
        let dayGroups = makeDayGroups(from: photos, metadataByPhotoID: metadataByPhotoID)
        let monthGroups = makeMonthGroups(from: dayGroups)

        let byYear = Dictionary(grouping: monthGroups) { group in
            String(group.key.prefix(4))
        }

        return byYear
            .map { year, months in
                PhotoTimelineYearGroup(
                    year: year,
                    months: months.sorted { $0.keyDate > $1.keyDate }
                )
            }
            .sorted { $0.year > $1.year }
    }

    private static func makeDayGroups(
        from photos: [Photo],
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot]
    ) -> [PhotoTimelineDayGroup] {
        let byDay = Dictionary(grouping: photos) { photo in
            DateFormatters.dayKey.string(
                from: metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt
            )
        }

        return byDay.compactMap { key, photos -> PhotoTimelineDayGroup? in
            guard let first = photos.first else { return nil }
            let keyDate = metadataByPhotoID[first.id]?.capturedAt ?? first.importedAt
            return PhotoTimelineDayGroup(
                key: key,
                keyDate: keyDate,
                photos: photos.sorted {
                    (metadataByPhotoID[$0.id]?.capturedAt ?? $0.importedAt)
                        > (metadataByPhotoID[$1.id]?.capturedAt ?? $1.importedAt)
                }
            )
        }
        .sorted { $0.keyDate > $1.keyDate }
    }

    private static func makeMonthGroups(from dayGroups: [PhotoTimelineDayGroup]) -> [PhotoTimelineMonthGroup] {
        let byMonth = Dictionary(grouping: dayGroups) { group in
            String(group.key.prefix(7))
        }

        return byMonth.compactMap { key, days -> PhotoTimelineMonthGroup? in
            guard let keyDate = days.map(\.keyDate).max() else { return nil }
            return PhotoTimelineMonthGroup(
                key: key,
                keyDate: keyDate,
                days: days.sorted { $0.keyDate > $1.keyDate }
            )
        }
        .sorted { $0.keyDate > $1.keyDate }
    }
}
