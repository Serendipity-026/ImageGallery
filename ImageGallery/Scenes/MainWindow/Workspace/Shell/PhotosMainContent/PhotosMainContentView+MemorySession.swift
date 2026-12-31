import AppKit

// The opt-in runner waits for termination. Avoid Accessibility snapshots while
// measuring, and never clear disk data or manufacture system-wide pressure.
extension PhotosMainContentView {
    func runMemorySession() async {
        let recorder = PerformanceMetricsRecorder.shared
        defer { NSApp.terminate(nil) }
        func pause(_ milliseconds: Int) async {
            try? await Task.sleep(for: .milliseconds(milliseconds))
        }
        func grid(in view: NSView?) -> NativePhotoGridScrollView? {
            if let scroll = view as? NativePhotoGridScrollView { return scroll }
            for child in view?.subviews ?? [] {
                if let scroll = grid(in: child) { return scroll }
            }
            return nil
        }
        // The model can publish a new scope before the staged AppKit snapshot
        // commits. Do not count a page which the next switch superseded.
        func waitForPage(_ count: Int) async -> Bool {
            for _ in 0..<100 {
                if let collection = grid(in: NSApp.mainWindow?.contentView)?.documentView as? NSCollectionView,
                   collection.numberOfSections > 0, collection.numberOfItems(inSection: 0) == count,
                   model.grid.visiblePhotos.count == count {
                    return true
                }
                await pause(100)
            }
            return false
        }
        func sampleViewport(_ stage: String) -> Bool {
            guard let collection = grid(in: NSApp.mainWindow?.contentView)?.documentView as? NSCollectionView else { return false }
            let items = collection.visibleItems().compactMap { $0 as? NativePhotoCollectionItem }
                .filter { $0.view.frame.intersects(collection.visibleRect) }
            guard !items.isEmpty else { return false }
            for item in items {
                recorder.recordEvent(stage + "Visible")
                if item.isShowingPlaceholder { recorder.recordEvent(stage + "Placeholder") }
            }
            return true
        }

        let cycles = Int(ProcessInfo.processInfo.environment["IG_MEMORY_CYCLES"] ?? "6") ?? 6
        guard (1...60).contains(cycles) else { return }
        model.sidebarSelection = .all
        guard await waitForPage(50_000) else { return }
        await pause(2200)
        guard await waitForPage(50_000) else { return }
        let mixed = model.grid.visiblePhotos[1].fileURL.pathExtension == "mp4"
        recorder.sampleMemory("ready")
        for cycle in 0..<cycles {
            guard model.grid.visiblePhotos.count == 50_000,
                  let scroll = grid(in: NSApp.mainWindow?.contentView) else { return }
            let clip = scroll.contentView
            let origin = clip.bounds.origin
            let distance = 120 + (cycle % 6) * 24
            for step in 1...(distance * 2) {
                let y = origin.y + CGFloat(min(step, 2 * distance - step)) * 96
                clip.scroll(to: CGPoint(x: origin.x, y: y))
                scroll.reflectScrolledClipView(clip)
                await pause(18)
                if step == distance {
                    guard abs(clip.bounds.minY - y) < 1 else { return }
                    recorder.sampleMemory("turn")
                }
            }
            await pause(500)
            guard abs(clip.bounds.minY - origin.y) < 1 else { return }
            guard sampleViewport("Browse") else { return }
            recorder.sampleMemory("browse")
            let photo = model.grid.visiblePhotos[cycle % (mixed ? LargeLibraryFixtureConfiguration.mixedSources.count : 6)]
            recorder.recordEvent("SessionOpen-" + photo.fileURL.pathExtension)
            openPhoto(photo)
            await pause(1200)
            guard model.grid.immersivePhotoID == photo.id else { return }
            recorder.sampleMemory("viewer")
            let kind = photo.fileURL.pathExtension.lowercased()
            recorder.sampleGridMemory("exit-" + kind)
            let start = recorder.beginInterval()
            let clock = ContinuousClock.now
            exitViewer()
            recorder.endInterval(start, name: "ViewerExitSync")
            recorder.sampleGridMemory("exitSyncEnd")
            // Wait for the retained grid to accept input before changing scope.
            // A fixed sleep alone can accidentally charge the next page to exit.
            var previous = clock
            var tick = start
            var ready = false
            while clock.duration(to: .now) < .seconds(8) {
                await pause(16)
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
                   !sharedTransition.isDissolving, sampleViewport("Return") {
                    recorder.endInterval(start, name: "ViewerGridReady")
                    recorder.sampleGridMemory("gridReady")
                    ready = true
                    break
                }
            }
            guard ready else { return }
            try? await Task.sleep(until: clock + .milliseconds(900), clock: .continuous)
            recorder.sampleMemory("return")
            model.sidebarSelection = .unfiled
            await pause(1200)
            guard await waitForPage(12_500) else { return }
            recorder.sampleMemory("unfiled")
            model.sidebarSelection = .all
            await pause(1200)
            guard await waitForPage(50_000) else { return }
            recorder.sampleMemory("all")
        }
        await pause(6000)
        recorder.sampleMemory("idle")
        await Task.detached(priority: .utility) { ThumbnailCache.shared.handleMemoryPressure() }.value
        recorder.sampleMemory("release")
        await pause(5000)
        recorder.sampleMemory("settled")
        recorder.flush()
    }
}
