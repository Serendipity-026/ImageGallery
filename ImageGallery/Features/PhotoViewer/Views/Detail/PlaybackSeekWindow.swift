import AVFoundation

/// Known duration and seekability are independent. A slider can represent only
/// one interval, so snap requests inside gaps to the nearest available edge.
nonisolated struct PlaybackSeekWindow: Equatable {
    private let intervals: [ClosedRange<Double>]

    init(duration: Double = 0, ranges: [CMTimeRange] = []) {
        intervals = ranges.compactMap { range in
            let start = range.start.seconds
            let end = range.end.seconds
            guard duration.isFinite, duration > 0, start.isFinite, end.isFinite,
                  max(0, start) < min(duration, end) else { return nil }
            return max(0, start)...min(duration, end)
        }
    }

    var bounds: ClosedRange<Double>? {
        guard let lower = intervals.map(\.lowerBound).min(),
              let upper = intervals.map(\.upperBound).max() else { return nil }
        return lower...upper
    }

    func target(_ seconds: Double) -> Double? {
        guard seconds.isFinite else { return nil }
        return intervals.map { min(max(seconds, $0.lowerBound), $0.upperBound) }
            .min { abs($0 - seconds) < abs($1 - seconds) }
    }
}
