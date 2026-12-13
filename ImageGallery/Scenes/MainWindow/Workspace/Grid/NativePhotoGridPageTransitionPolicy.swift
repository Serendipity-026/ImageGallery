import Foundation

/// Keeps sidebar-range changes responsive without revealing an unprepared
/// first viewport. The warm-up is intentionally brief: a slow source must
/// never freeze the previous collection page indefinitely.
nonisolated enum NativePhotoGridPageTransitionPolicy {
    static let firstViewportPhotoLimit = 8
    static let maximumWarmupNanoseconds: UInt64 = 180_000_000

    static func shouldStage(incomingIDs: [UUID], currentIDs: [UUID]?) -> Bool {
        guard !incomingIDs.isEmpty,
              let currentIDs,
              !currentIDs.isEmpty else {
            return false
        }
        return incomingIDs != currentIDs
    }
}
