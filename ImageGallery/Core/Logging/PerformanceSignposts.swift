import os

/// Stable Instruments markers for the app's user-visible performance paths.
///
/// Keep names static: that makes them easy to filter in the Points of Interest
/// instrument and avoids putting user data such as file names into trace data.
enum PerformanceSignposts {
    // Sync discipline: immutable value carrying only signpost IDs; no shared mutable state crosses threads.
    nonisolated struct Interval: @unchecked Sendable {
        let signpostID: OSSignpostID
        let metricsInterval: PerformanceMetricsRecorder.Interval?
    }

    nonisolated private static let log = OSLog(subsystem: Log.subsystem, category: "performance")

    nonisolated private static func begin(_ name: StaticString) -> Interval {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: name, signpostID: id)
        return Interval(
            signpostID: id,
            metricsInterval: PerformanceMetricsRecorder.shared.beginInterval()
        )
    }

    nonisolated private static func end(_ interval: Interval, name: StaticString, metricName: String) {
        os_signpost(.end, log: log, name: name, signpostID: interval.signpostID)
        PerformanceMetricsRecorder.shared.endInterval(interval.metricsInterval, name: metricName)
    }

    nonisolated static func beginThumbnailDecode() -> Interval {
        begin("ThumbnailDecode")
    }

    nonisolated static func endThumbnailDecode(_ interval: Interval) {
        end(interval, name: "ThumbnailDecode", metricName: "ThumbnailDecode")
    }

    nonisolated static func beginDiskThumbnailRead() -> Interval {
        begin("DiskThumbnailRead")
    }

    nonisolated static func endDiskThumbnailRead(_ interval: Interval) {
        end(interval, name: "DiskThumbnailRead", metricName: "DiskThumbnailRead")
    }

    nonisolated static func beginDiskThumbnailWrite() -> Interval {
        begin("DiskThumbnailWrite")
    }

    nonisolated static func endDiskThumbnailWrite(_ interval: Interval) {
        end(interval, name: "DiskThumbnailWrite", metricName: "DiskThumbnailWrite")
    }

    nonisolated static func beginDiskThumbnailTrim() -> Interval {
        begin("DiskThumbnailTrim")
    }

    nonisolated static func endDiskThumbnailTrim(_ interval: Interval) {
        end(interval, name: "DiskThumbnailTrim", metricName: "DiskThumbnailTrim")
    }

    nonisolated static func beginGridSnapshotSync() -> Interval {
        begin("GridSnapshotSync")
    }

    nonisolated static func endGridSnapshotSync(_ interval: Interval) {
        end(interval, name: "GridSnapshotSync", metricName: "GridSnapshotSync")
    }

    nonisolated static func beginVisiblePhotoDerivation() -> Interval {
        begin("VisiblePhotoDerivation")
    }

    nonisolated static func endVisiblePhotoDerivation(_ interval: Interval) {
        end(interval, name: "VisiblePhotoDerivation", metricName: "VisiblePhotoDerivation")
    }

    nonisolated static func beginDuplicateGroupDerivation() -> Interval {
        begin("DuplicateGroupDerivation")
    }

    nonisolated static func endDuplicateGroupDerivation(_ interval: Interval) {
        end(interval, name: "DuplicateGroupDerivation", metricName: "DuplicateGroupDerivation")
    }

    nonisolated static func beginGridSnapshotApply() -> Interval {
        begin("GridSnapshotApply")
    }

    nonisolated static func endGridSnapshotApply(_ interval: Interval) {
        end(interval, name: "GridSnapshotApply", metricName: "GridSnapshotApply")
    }

    nonisolated static func beginGridInitialSnapshotApply() -> Interval {
        begin("GridInitialSnapshotApply")
    }

    nonisolated static func endGridInitialSnapshotApply(_ interval: Interval) {
        end(interval, name: "GridInitialSnapshotApply", metricName: "GridInitialSnapshotApply")
    }

    nonisolated static func beginGridSnapshotBuild() -> Interval {
        begin("GridSnapshotBuild")
    }

    nonisolated static func endGridSnapshotBuild(_ interval: Interval) {
        end(interval, name: "GridSnapshotBuild", metricName: "GridSnapshotBuild")
    }

    nonisolated static func beginPhotoMetadataSnapshotBuild() -> Interval {
        begin("PhotoMetadataSnapshotBuild")
    }

    nonisolated static func endPhotoMetadataSnapshotBuild(_ interval: Interval) {
        end(interval, name: "PhotoMetadataSnapshotBuild", metricName: "PhotoMetadataSnapshotBuild")
    }

    nonisolated static func beginPhotoIdentitySnapshotBuild() -> Interval {
        begin("PhotoIdentitySnapshotBuild")
    }

    nonisolated static func endPhotoIdentitySnapshotBuild(_ interval: Interval) {
        end(interval, name: "PhotoIdentitySnapshotBuild", metricName: "PhotoIdentitySnapshotBuild")
    }

    nonisolated static func beginGridDataMapBuild() -> Interval {
        begin("GridDataMapBuild")
    }

    nonisolated static func endGridDataMapBuild(_ interval: Interval) {
        end(interval, name: "GridDataMapBuild", metricName: "GridDataMapBuild")
    }

    nonisolated static func beginExternalFileAvailabilityFetch() -> Interval {
        begin("ExternalFileAvailabilityFetch")
    }

    nonisolated static func endExternalFileAvailabilityFetch(_ interval: Interval) {
        end(interval, name: "ExternalFileAvailabilityFetch", metricName: "ExternalFileAvailabilityFetch")
    }

    nonisolated static func beginExternalFileAvailabilityScan() -> Interval {
        begin("ExternalFileAvailabilityScan")
    }

    nonisolated static func endExternalFileAvailabilityScan(_ interval: Interval) {
        end(interval, name: "ExternalFileAvailabilityScan", metricName: "ExternalFileAvailabilityScan")
    }

    nonisolated static func beginStartupRecyclePurge() -> Interval {
        begin("StartupRecyclePurge")
    }

    nonisolated static func endStartupRecyclePurge(_ interval: Interval) {
        end(interval, name: "StartupRecyclePurge", metricName: "StartupRecyclePurge")
    }

    nonisolated static func beginBatchRotation() -> Interval {
        begin("BatchRotation")
    }

    nonisolated static func endBatchRotation(_ interval: Interval) {
        end(interval, name: "BatchRotation", metricName: "BatchRotation")
    }

    nonisolated static func sidebarToggleRequested() {
        os_signpost(.event, log: log, name: "SidebarToggle")
        PerformanceMetricsRecorder.shared.recordEvent("SidebarToggle")
    }

    nonisolated static func gridHostingContentReloaded() {
        os_signpost(.event, log: log, name: "GridHostingContentReload")
        PerformanceMetricsRecorder.shared.recordEvent("GridHostingContentReload")
    }

    nonisolated static func thumbnailPrefetchConfigured() {
        os_signpost(.event, log: log, name: "ThumbnailPrefetchConfiguration")
        PerformanceMetricsRecorder.shared.recordEvent("ThumbnailPrefetchConfiguration")
    }

    nonisolated static func viewerRequested() {
        os_signpost(.event, log: log, name: "ViewerRequested")
        PerformanceMetricsRecorder.shared.recordViewerRequested()
    }

    nonisolated static func viewerPresented() {
        os_signpost(.event, log: log, name: "ViewerPresented")
        PerformanceMetricsRecorder.shared.recordViewerPresented()
    }

    nonisolated static func mainWindowPresented() {
        os_signpost(.event, log: log, name: "MainWindowPresented")
        PerformanceMetricsRecorder.shared.recordEvent("MainWindowPresented")
        PerformanceMetricsRecorder.shared.startupMilestone("StartupToWindowAppear")
    }
}
