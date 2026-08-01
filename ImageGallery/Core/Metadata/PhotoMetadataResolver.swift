import Foundation

nonisolated struct PhotoMetadataDraft: Equatable, Sendable {
    let capturedAt: Date
    let captureDateSource: PhotoCaptureDateSource
    let fileCreatedAt: Date?
    let originalTimeZoneOffsetMinutes: Int?
    let originalDateTimeText: String?
    let camera: String?
    let lens: String?
    let focalLengthMM: Double?
    let apertureFNumber: Double?
    let exposureSeconds: Double?
    let iso: Int?
}

nonisolated enum PhotoMetadataResolver {
    /// Resolves the effective library date while preserving provenance.
    /// Missing EXIF offsets are interpreted as a floating wall-clock encoded in
    /// UTC. This is deterministic across Macs and the original text is retained
    /// so the value can be displayed or reinterpreted without rereading a file.
    static func resolve(
        exif: PhotoEXIF,
        fileCreatedAt: Date?,
        importedAt: Date,
        preferredSource: DefaultTimeSource,
        readsEXIF: Bool
    ) -> PhotoMetadataDraft {
        let exifDate = readsEXIF ? parseOriginalDate(exif) : nil
        let effective: (Date, PhotoCaptureDateSource)
        switch preferredSource {
        case .exif:
            if let exifDate {
                effective = (exifDate.date, .exifOriginal)
            } else if let fileCreatedAt {
                effective = (fileCreatedAt, .fileCreation)
            } else {
                effective = (importedAt, .importTime)
            }
        case .createdAt:
            effective = fileCreatedAt.map { ($0, .fileCreation) } ?? (importedAt, .importTime)
        case .importedAt:
            effective = (importedAt, .importTime)
        @unknown default:
            effective = (importedAt, .importTime)
        }

        return PhotoMetadataDraft(
            capturedAt: effective.0,
            captureDateSource: effective.1,
            fileCreatedAt: fileCreatedAt,
            originalTimeZoneOffsetMinutes: exifDate?.offsetMinutes,
            originalDateTimeText: readsEXIF ? exif.originalDateTimeText : nil,
            camera: readsEXIF ? exif.camera : nil,
            lens: readsEXIF ? exif.lens : nil,
            focalLengthMM: readsEXIF ? exif.focalLengthMM : nil,
            apertureFNumber: readsEXIF ? exif.apertureFNumber : nil,
            exposureSeconds: readsEXIF ? exif.exposureSeconds : nil,
            iso: readsEXIF ? exif.isoValue : nil
        )
    }

    private static func parseOriginalDate(_ exif: PhotoEXIF) -> (date: Date, offsetMinutes: Int?)? {
        guard let text = exif.originalDateTimeText,
              text.count == 19,
              text[text.index(text.startIndex, offsetBy: 4)] == ":",
              text[text.index(text.startIndex, offsetBy: 7)] == ":",
              text[text.index(text.startIndex, offsetBy: 10)] == " ",
              text[text.index(text.startIndex, offsetBy: 13)] == ":",
              text[text.index(text.startIndex, offsetBy: 16)] == ":",
              let year = integer(in: text, 0..<4),
              let month = integer(in: text, 5..<7),
              let day = integer(in: text, 8..<10),
              let hour = integer(in: text, 11..<13),
              let minute = integer(in: text, 14..<16),
              let second = integer(in: text, 17..<19)
        else { return nil }
        let offsetMinutes = parseOffsetMinutes(exif.originalTimeZoneOffsetText)
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US_POSIX")
        calendar.timeZone = offsetMinutes.flatMap {
            TimeZone(secondsFromGMT: $0 * 60)
        } ?? TimeZone(secondsFromGMT: 0)!

        let requested = DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute,
            second: second
        )
        guard let date = calendar.date(from: requested) else { return nil }
        let resolved = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: date
        )
        guard resolved.year == year,
              resolved.month == month,
              resolved.day == day,
              resolved.hour == hour,
              resolved.minute == minute,
              resolved.second == second
        else { return nil }
        return (date, offsetMinutes)
    }

    private static func integer(in text: String, _ offsets: Range<Int>) -> Int? {
        let start = text.index(text.startIndex, offsetBy: offsets.lowerBound)
        let end = text.index(text.startIndex, offsetBy: offsets.upperBound)
        return Int(text[start..<end])
    }

    static func parseOffsetMinutes(_ text: String?) -> Int? {
        guard let text,
              text.count == 6,
              text[text.index(text.startIndex, offsetBy: 3)] == ":",
              text.first == "+" || text.first == "-",
              let hours = Int(text.dropFirst().prefix(2)),
              let minutes = Int(text.suffix(2)),
              hours <= 14,
              minutes < 60,
              !(hours == 14 && minutes != 0)
        else { return nil }
        let magnitude = hours * 60 + minutes
        return text.first == "-" ? -magnitude : magnitude
    }
}
