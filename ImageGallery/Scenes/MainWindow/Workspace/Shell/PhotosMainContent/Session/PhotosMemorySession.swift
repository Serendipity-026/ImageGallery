//
//  PhotosMemorySession.swift
//  ImageGallery
//
//  Opt-in staged memory measurement session driven by the main content view.
//

import AppKit

@MainActor
struct PhotosMemorySession {
    let model: ContentViewModel
    let sharedTransition: PhotoViewerTransitionState
    let openPhoto: (Photo) -> Void
    let exitViewer: () -> Void

    func run() async {
        let recorder = PerformanceMetricsRecorder.shared
        defer { NSApp.terminate(nil) }
        let cycles = Int(ProcessInfo.processInfo.environment["IG_MEMORY_CYCLES"] ?? "6") ?? 6
        guard (1...60).contains(cycles) else { return }
        model.sidebarSelection = .all
        guard await memoryWaitForPage(50_000) else { return }
        await memoryPause(2200)
        guard await memoryWaitForPage(50_000) else { return }
        let mixed = model.grid.visiblePhotos[1].fileURL.pathExtension == "mp4"
        recorder.sampleMemory("ready")
        for cycle in 0..<cycles {
            guard await runMemoryCycle(cycle, mixed: mixed, recorder: recorder) else { return }
        }
        await memoryPause(6000)
        recorder.sampleMemory("idle")
        await Task.detached(priority: .utility) { ThumbnailCache.shared.handleMemoryPressure() }.value
        recorder.sampleMemory("release")
        await memoryPause(5000)
        recorder.sampleMemory("settled")
        recorder.flush()
    }

    private func memoryPause(_ milliseconds: Int) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }

    private func memoryGrid(in view: NSView?) -> NativePhotoGridScrollView? {
        if let scroll = view as? NativePhotoGridScrollView { return scroll }
        for child in view?.subviews ?? [] {
            if let scroll = memoryGrid(in: child) { return scroll }
        }
        return nil
    }

    // The model can publish a new scope before the staged AppKit snapshot
    // commits. Do not count a page which the next switch superseded.
    private func memoryWaitForPage(_ count: Int) async -> Bool {
        for _ in 0..<100 {
            if let collection = memoryGrid(in: NSApp.mainWindow?.contentView)?.documentView as? NSCollectionView,
               collection.numberOfSections > 0, collection.numberOfItems(inSection: 0) == count,
               model.grid.visiblePhotos.count == count {
                return true
            }
            await memoryPause(100)
        }
        return false
    }

    private func memorySampleViewport(_ stage: String) -> Bool {
        let recorder = PerformanceMetricsRecorder.shared
        guard let collection = memoryGrid(in: NSApp.mainWindow?.contentView)?.documentView as? NSCollectionView else { return false }
        let items = collection.visibleItems().compactMap { $0 as? NativePhotoCollectionItem }
            .filter { $0.view.frame.intersects(collection.visibleRect) }
        guard !items.isEmpty else { return false }
        for item in items {
            recorder.recordEvent(stage + "Visible")
            if item.isShowingPlaceholder { recorder.recordEvent(stage + "Placeholder") }
        }
        return true
    }

    /// One browse/open/exit/scope-switch cycle against the 50k fixture.
    /// Returns false as soon as the staged UI stops matching the expected page.
    private func runMemoryCycle(
        _ cycle: Int,
        mixed: Bool,
        recorder: PerformanceMetricsRecorder
    ) async -> Bool {
        guard model.grid.visiblePhotos.count == 50_000,
              let scroll = memoryGrid(in: NSApp.mainWindow?.contentView) else { return false }
        let clip = scroll.contentView
        let origin = clip.bounds.origin
        let distance = 120 + (cycle % 6) * 24
        guard await scrollMemoryViewport(scroll: scroll, clip: clip, origin: origin, distance: distance, recorder: recorder) else {
            return false
        }
        await memoryPause(500)
        guard abs(clip.bounds.minY - origin.y) < 1 else { return false }
        guard memorySampleViewport("Browse") else { return false }
        recorder.sampleMemory("browse")
        let photo = model.grid.visiblePhotos[cycle % (mixed ? LargeLibraryFixtureConfiguration.mixedSources.count : 6)]
        recorder.recordEvent("SessionOpen-" + photo.fileURL.pathExtension)
        openPhoto(photo)
        await memoryPause(1200)
        guard model.grid.immersivePhotoID == photo.id else { return false }
        recorder.sampleMemory("viewer")
        let kind = photo.fileURL.pathExtension.lowercased()
        recorder.sampleGridMemory("exit-" + kind)
        guard await exitMemoryViewer(kind: kind, recorder: recorder) else { return false }
        recorder.sampleMemory("return")
        model.sidebarSelection = .unfiled
        await memoryPause(1200)
        guard await memoryWaitForPage(12_500) else { return false }
        recorder.sampleMemory("unfiled")
        model.sidebarSelection = .all
        await memoryPause(1200)
        guard await memoryWaitForPage(50_000) else { return false }
        recorder.sampleMemory("all")
        return true
    }

    private func scrollMemoryViewport(
        scroll: NativePhotoGridScrollView,
        clip: NSClipView,
        origin: CGPoint,
        distance: Int,
        recorder: PerformanceMetricsRecorder
    ) async -> Bool {
        for step in 1...(distance * 2) {
            let y = origin.y + CGFloat(min(step, 2 * distance - step)) * 96
            clip.scroll(to: CGPoint(x: origin.x, y: y))
            scroll.reflectScrolledClipView(clip)
            await memoryPause(18)
            if step == distance {
                guard abs(clip.bounds.minY - y) < 1 else { return false }
                recorder.sampleMemory("turn")
            }
        }
        return true
    }

    // Wait for the retained grid to accept input before changing scope.
    // A fixed sleep alone can accidentally charge the next page to exit.
    private func exitMemoryViewer(kind: String, recorder: PerformanceMetricsRecorder) async -> Bool {
        let start = recorder.beginInterval()
        let clock = ContinuousClock.now
        exitViewer()
        recorder.endInterval(start, name: "ViewerExitSync")
        recorder.sampleGridMemory("exitSyncEnd")
        var previous = clock
        var tick = start
        var ready = false
        while clock.duration(to: .now) < .seconds(8) {
            await memoryPause(16)
            recorder.endInterval(tick, name: "ViewerReturnTick")
            recorder.endInterval(tick, name: "ViewerReturnTick-" + kind)
            tick = recorder.beginInterval()
            let now = ContinuousClock.now
            if previous.duration(to: now) > .milliseconds(50) {
                recorder.recordEvent("ReturnGapOver50ms")
                recorder.sampleGridMemory("returnGap")
            }
            previous = now
            if model.grid.immersivePhotoID == nil, !sharedTransition.isReversing,
               !sharedTransition.isDissolving, memorySampleViewport("Return") {
                recorder.endInterval(start, name: "ViewerGridReady")
                recorder.sampleGridMemory("gridReady")
                ready = true
                break
            }
        }
        guard ready else { return false }
        try? await Task.sleep(until: clock + .milliseconds(900), clock: .continuous)
        return true
    }
}
