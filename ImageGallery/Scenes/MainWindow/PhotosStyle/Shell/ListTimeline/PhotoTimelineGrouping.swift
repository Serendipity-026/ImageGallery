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
    static func makeYearGroups(from photos: [Photo]) -> [PhotoTimelineYearGroup] {
        let dayGroups = makeDayGroups(from: photos)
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

    private static func makeDayGroups(from photos: [Photo]) -> [PhotoTimelineDayGroup] {
        let byDay = Dictionary(grouping: photos) { photo in
            DateFormatters.dayKey.string(from: photo.importedAt)
        }

        return byDay.compactMap { key, photos -> PhotoTimelineDayGroup? in
            guard let keyDate = photos.first?.importedAt else { return nil }
            return PhotoTimelineDayGroup(
                key: key,
                keyDate: keyDate,
                photos: photos.sorted { $0.importedAt > $1.importedAt }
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
