import os

/// Stable Instruments markers for the app's user-visible performance paths.
///
/// Keep names static: that makes them easy to filter in the Points of Interest
/// instrument and avoids putting user data such as file names into trace data.
enum PerformanceSignposts {
    nonisolated private static let log = OSLog(subsystem: Log.subsystem, category: "performance")

    nonisolated static func beginThumbnailDecode() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "ThumbnailDecode", signpostID: id)
        return id
    }

    nonisolated static func endThumbnailDecode(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "ThumbnailDecode", signpostID: id)
    }

    nonisolated static func beginDiskThumbnailRead() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "DiskThumbnailRead", signpostID: id)
        return id
    }

    nonisolated static func endDiskThumbnailRead(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "DiskThumbnailRead", signpostID: id)
    }

    nonisolated static func beginDiskThumbnailWrite() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "DiskThumbnailWrite", signpostID: id)
        return id
    }

    nonisolated static func endDiskThumbnailWrite(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "DiskThumbnailWrite", signpostID: id)
    }

    nonisolated static func beginDiskThumbnailTrim() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "DiskThumbnailTrim", signpostID: id)
        return id
    }

    nonisolated static func endDiskThumbnailTrim(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "DiskThumbnailTrim", signpostID: id)
    }

    nonisolated static func beginGridSnapshotSync() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "GridSnapshotSync", signpostID: id)
        return id
    }

    nonisolated static func endGridSnapshotSync(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "GridSnapshotSync", signpostID: id)
    }

    nonisolated static func beginBatchRotation() -> OSSignpostID {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: "BatchRotation", signpostID: id)
        return id
    }

    nonisolated static func endBatchRotation(_ id: OSSignpostID) {
        os_signpost(.end, log: log, name: "BatchRotation", signpostID: id)
    }

    nonisolated static func sidebarToggleRequested() {
        os_signpost(.event, log: log, name: "SidebarToggle")
    }

    nonisolated static func gridHostingContentReloaded() {
        os_signpost(.event, log: log, name: "GridHostingContentReload")
    }

    nonisolated static func thumbnailPrefetchConfigured() {
        os_signpost(.event, log: log, name: "ThumbnailPrefetchConfiguration")
    }
}
