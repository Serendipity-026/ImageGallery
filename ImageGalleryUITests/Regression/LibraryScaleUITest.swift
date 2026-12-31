import XCTest

/// Opt-in harness for verified Release fixtures. No default app launch.
nonisolated final class LibraryScaleUITest: XCTestCase {
    @MainActor
    func test_gridAtScale() throws {
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        guard let paths = env["IG_SCALE_PROFILES"], let binary = env["IG_SCALE_APP"],
              let run = env["IG_SCALE_ID"] else { throw XCTSkip("Run scripts/library-scale.py") }
        let profiles = try JSONDecoder().decode([String: String].self, from: Data(paths.utf8))
        XCTAssertFalse(profiles.isEmpty)
        for count in profiles.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            let root = URL(fileURLWithPath: try XCTUnwrap(profiles[count]))
            XCTAssertNotNil(UUID(uuidString: root.lastPathComponent))
            XCTAssertEqual(root.deletingLastPathComponent().lastPathComponent, "PerformanceRuns")
            let cycles = Int(env["IG_MEMORY_SESSION"] ?? "0") ?? 0
            let session = cycles > 0
            for mode in (session ? ["session"] : ["first", "repeat"]) {
                let app = XCUIApplication(url: URL(fileURLWithPath: binary))
                app.launchEnvironment["IMAGEGALLERY_PERFORMANCE_FIXTURE"] = "1"
                app.launchArguments = [
                    "-ApplePersistenceIgnoreState", "YES",
                    "-performance-storage-root", root.path,
                    "-performance-defaults-suite", "com.iridescent.ImageGallery.Performance." + root.lastPathComponent,
                    "-performance-metrics-file", root.appendingPathComponent("Metrics/\(run)-\(mode).json").path
                ]
                if session {
                    app.launchArguments.append("-performance-memory-session")
                    app.launchEnvironment["IG_MEMORY_CYCLES"] = String(cycles)
                }
                let sweep = env["IG_FRAME_SWEEP"] == "1"
                if sweep { app.launchArguments.append("-performance-grid-sweep") }
                let start = ProcessInfo.processInfo.systemUptime
                app.launch()
                defer { if app.state != .notRunning { app.terminate() } }
                if session {
                    XCTAssertTrue(app.wait(for: .notRunning, timeout: TimeInterval(60 + cycles * 30)))
                    continue
                }
                if sweep {
                    // Avoid accessibility snapshots during the measured path.
                    Thread.sleep(forTimeInterval: 8)
                    XCTAssertTrue(app.scrollViews["nativePhotoGridSweepComplete"].waitForExistence(timeout: 30))
                    app.typeKey("q", modifierFlags: .command)
                    XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
                    continue
                }
                let first = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'")).firstMatch
                XCTAssertTrue(first.waitForExistence(timeout: 35))
                let launch = ProcessInfo.processInfo.systemUptime - start
                let original = first.identifier
                let grid = app.scrollViews["nativePhotoGrid"]
                let point = grid.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                let stress = env["IG_SCROLL_STRESS"] == "1"
                let steps = stress ? 8 : 4
                let distance: CGFloat = stress ? 1440 : 720
                let scrollStart = ProcessInfo.processInfo.systemUptime
                for _ in 0..<steps { point.scroll(byDeltaX: 0, deltaY: distance) }
                XCTAssertNotEqual(original, first.identifier)
                for _ in 0..<steps { point.scroll(byDeltaX: 0, deltaY: -distance) }
                if stress {
                    XCTAssertEqual(first.identifier, original)
                }
                let scroll = ProcessInfo.processInfo.systemUptime - scrollStart
                app.typeKey("f", modifierFlags: .command)
                XCTAssertTrue(app.searchFields["libraryToolbarSearch"].waitForExistence(timeout: 5))
                let searchStart = ProcessInfo.processInfo.systemUptime
                app.typeText("phase7-00091")
                let target = app.groups.matching(NSPredicate(format: "label == 'phase7-00091.jpg'")).firstMatch
                XCTAssertTrue(target.waitForExistence(timeout: 10))
                XCTAssertEqual(first.label, "phase7-00091.jpg")
                let search = ProcessInfo.processInfo.systemUptime - searchStart
                app.typeKey("a", modifierFlags: .command)
                app.typeKey(.delete, modifierFlags: [])
                app.typeKey(.escape, modifierFlags: [])
                XCTAssertTrue(first.waitForExistence(timeout: 8))
                print("ScaleRun count=\(count) mode=\(mode) launch=\(launch) scroll=\(scroll) search=\(search)")
                app.typeKey("q", modifierFlags: .command)
                XCTAssertTrue(app.wait(for: .notRunning, timeout: 12))
            }
        }
    }
}
