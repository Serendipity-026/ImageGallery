import Foundation

/// Keeps sidebar-range changes responsive without revealing an unprepared
/// first viewport. The warm-up is intentionally brief: a slow source must
/// never freeze the previous collection page indefinitely.
nonisolated enum NativePhotoGridPageTransitionPolicy {
    static let firstViewportPhotoLimit = 8
    static let maximumWarmupNanoseconds: UInt64 = 180_000_000

    // Prefer the restored item, including near the end of a collection.
    // Bound the slice before resolving URLs so mixed pages never scan ahead.
    static func viewportIDs(in ids: [UUID], target: UUID?) -> ArraySlice<UUID> {
        let anchor = target.flatMap { ids.firstIndex(of: $0) } ?? 0
        let start = min(anchor, max(0, ids.count - firstViewportPhotoLimit))
        return ids.dropFirst(start).prefix(firstViewportPhotoLimit)
    }

    // A staged page already has real viewport geometry. Prepare whole rows
    // around the restored position, including the start of the target row.
    // Keep large renditions bounded even on a dense grid.
    static func transitionIDs(
        in ids: [UUID], target: UUID?, visible: ClosedRange<Int>?, columns: Int, pixelSize: CGFloat
    ) -> ArraySlice<UUID> {
        guard let visible, !ids.isEmpty, columns > 0 else {
            return viewportIDs(in: ids, target: target)
        }
        let limit = pixelSize > 512 ? 8 : 32
        let count = min(ids.count, limit, max(firstViewportPhotoLimit, visible.count + columns))
        let index = target.flatMap { ids.firstIndex(of: $0) } ?? 0
        let rowStart = index - index % columns
        let preferred: Int
        if visible.contains(index) {
            preferred = visible.lowerBound
        } else if index > visible.upperBound {
            preferred = max(0, rowStart + columns - visible.count)
        } else {
            preferred = rowStart
        }
        // When the viewport itself exceeds the budget the target must still
        // be inside the slice. Near the end, fill unused places from above.
        let start = min(ids.count - count, max(index - count + 1, min(index, preferred)))
        return ids[start..<(start + count)]
    }

    // AppKit can configure up to three viewports as a page is installed.
    // Only read existing renditions for this outer area. Count the primary
    // slice against the same limit, and skip it entirely at high quality.
    static func cachedSurroundingIDs(
        in ids: [UUID], primary: ArraySlice<UUID>, visibleCount: Int, pixelSize: CGFloat
    ) -> [UUID] {
        guard !primary.isEmpty, pixelSize <= 512, visibleCount > 0 else { return [] }
        let count = min(ids.count, min(20, visibleCount) * 3)
        guard count > primary.count else { return [] }
        let before = min(visibleCount, count - primary.count)
        let start = min(ids.count - count, max(0, primary.startIndex - before))
        let end = start + count
        return Array(ids[primary.endIndex..<end]) + ids[start..<primary.startIndex].reversed()
    }

    static func shouldStage(incomingIDs: [UUID], currentIDs: [UUID]?) -> Bool {
        guard !incomingIDs.isEmpty,
              let currentIDs,
              !currentIDs.isEmpty else {
            return false
        }
        return incomingIDs != currentIDs
    }
}
