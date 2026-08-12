import XCTest

/// Opt-in UI interaction baselines. These measure the real AppKit split-view
/// transition, not merely the action closure that triggers it.
final class PerformanceBaselineTests: XCTestCase {
    private static let enabledEnvironmentKey = "IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES"
    private var app: XCUIApplication!
    private var uiTestRoot: URL!
    private var defaultsSuiteName: String!

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment[Self.enabledEnvironmentKey] == "1",
            "Performance baselines are opt-in; set \(Self.enabledEnvironmentKey)=1 to run them."
        )

        uiTestRoot = makeUITestRoot()
        defaultsSuiteName = "com.iridescent.ImageGallery.UITests.Performance.\(UUID().uuidString)"
        app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        app.launchEnvironment["IMAGEGALLERY_UI_TEST"] = "1"
        app.launchArguments = [
            // Must be present before AppKit initializes. On macOS the test
            // runner can otherwise restore a persisted scene instead of
            // creating the primary Window measured by these baselines.
            "-ApplePersistenceIgnoreState", "YES",
            "-uitest-storage-root", uiTestRoot.path,
            "-uitest-defaults-suite", defaultsSuiteName,
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US@currency=USD",
        ]
    }

    override func tearDown() {
        app?.terminate()
        if let uiTestRoot {
            try? FileManager.default.removeItem(at: uiTestRoot)
        }
        if let defaultsSuiteName,
           let defaults = UserDefaults(suiteName: defaultsSuiteName) {
            defaults.removePersistentDomain(forName: defaultsSuiteName)
        }
        super.tearDown()
    }

    private func makeUITestRoot() -> URL {
        // The UI-test runner can be sandboxed under its own container, so its
        // home is not necessarily the target app's home. Derive the common
        // Library/Containers parent in the same way as BaseUITestCase; the
        // target validates this exact app-container path before opening its
        // SwiftData store.
        let runnerHome = FileManager.default.homeDirectoryForCurrentUser
        let runnerHomePath = runnerHome.standardizedFileURL.path
        let containersDirectory: URL
        if let containerRange = runnerHomePath.range(of: "/Library/Containers/") {
            let userHomePath = String(runnerHomePath[..<containerRange.lowerBound])
            containersDirectory = URL(fileURLWithPath: userHomePath, isDirectory: true)
                .appendingPathComponent("Library/Containers", isDirectory: true)
        } else {
            containersDirectory = runnerHome
                .appendingPathComponent("Library/Containers", isDirectory: true)
        }

        // Do not create this directory in the test runner: only the target
        // app can write to its sandbox. AppRuntimeEnvironment validates this
        // UUID child and creates it during target-app startup.
        return containersDirectory
            .appendingPathComponent("com.iridescent.ImageGallery/Data", isDirectory: true)
            .appendingPathComponent("Library/Application Support/ImageGallery/UITestRuns", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
    }

    func testColdLaunchBaseline() {
        // XCTApplicationLaunchMetric relies on a system measurement helper
        // that is occasionally unavailable on a developer Mac. Keep it for
        // native launch instrumentation and include the clock metric so the
        // same launch operation still yields a quantitative baseline.
        measure(metrics: [XCTApplicationLaunchMetric(), XCTClockMetric()], options: measurementOptions) {
            app.launch()
        }
    }

    func testSidebarToggleBaseline() {
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 8))

        measure(metrics: interactionMetrics, options: measurementOptions) {
            app.typeKey("\\", modifierFlags: .command)
            settleSplitView()
            app.typeKey("\\", modifierFlags: .command)
            settleSplitView()
        }
    }

    func testFastGridScrollBaseline() {
        app.launchArguments += ["-uitest-auto-import"]
        app.launchEnvironment["IMAGEGALLERY_UI_TEST_IMPORT_FIXTURE"] = "1"
        app.launch()
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 12))
        let collection = grid.descendants(matching: .collectionView).firstMatch
        XCTAssertTrue(collection.waitForExistence(timeout: 4))

        measure(metrics: interactionMetrics, options: measurementOptions) {
            collection.click()
            for _ in 0..<8 {
                app.typeKey(.pageDown, modifierFlags: [])
            }
            for _ in 0..<4 {
                app.typeKey(.pageUp, modifierFlags: [])
            }
        }
    }

    func testWindowResizeBaseline() {
        app.launch()
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 8))
        let originalFrame = window.frame

        measure(metrics: interactionMetrics, options: measurementOptions) {
            resize(window, toWidth: 900, height: 680)
            resize(window, toWidth: 1_440, height: 900)
            resize(window, toWidth: originalFrame.width, height: originalFrame.height)
        }
    }

    private var interactionMetrics: [XCTMetric] {
        // XCTMemoryMetric includes a per-iteration physical-memory delta that
        // is too noisy for an automated regression signal on macOS. Peak
        // memory remains an Instruments checkpoint; timing and CPU stay in
        // the repeatable Xcode baseline.
        [XCTClockMetric(), XCTCPUMetric()]
    }

    private var measurementOptions: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    private func settleSplitView() {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.35))
    }

    private func resize(_ window: XCUIElement, toWidth width: CGFloat, height: CGFloat) {
        let frame = window.frame
        guard frame.width > 0, frame.height > 0 else { return }
        let resizeHandle = window.coordinate(
            withNormalizedOffset: CGVector(dx: 0.995, dy: 0.995)
        )
        let destination = window.coordinate(
            withNormalizedOffset: CGVector(
                dx: width / frame.width,
                dy: height / frame.height
            )
        )
        resizeHandle.press(forDuration: 0.05, thenDragTo: destination)
    }
}
