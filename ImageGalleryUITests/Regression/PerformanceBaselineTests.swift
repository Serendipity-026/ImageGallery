import XCTest

/// Opt-in UI interaction baselines. These measure the real AppKit split-view
/// transition, not merely the action closure that triggers it.
nonisolated final class PerformanceBaselineTests: XCTestCase, @unchecked Sendable {
    @MainActor
    private static let enabledEnvironmentKey = "IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES"
    @MainActor
    private var app: XCUIApplication!
    @MainActor
    private var isolation: UITestIsolation?

    nonisolated override func setUpWithError() throws {
        try super.setUpWithError()
        try MainActor.assumeIsolated {
            try XCTSkipUnless(
                ProcessInfo.processInfo.environment[Self.enabledEnvironmentKey] == "1",
                "Performance baselines are opt-in; set \(Self.enabledEnvironmentKey)=1 to run them."
            )

            let run = UITestIsolation()
            isolation = run
            app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
            run.configure(app)
            app.launchArguments += [
                "-AppleLanguages", "(en)",
                "-AppleLocale", "en_US@currency=USD",
            ]
        }
    }

    nonisolated override func tearDown() {
        MainActor.assumeIsolated {
            app?.terminate()
            isolation?.clearDefaults()
        }
        super.tearDown()
    }

    @MainActor
    func testColdLaunchBaseline() {
        // XCTApplicationLaunchMetric relies on a system measurement helper
        // that is occasionally unavailable on a developer Mac. Keep it for
        // native launch instrumentation and include the clock metric so the
        // same launch operation still yields a quantitative baseline.
        measure(metrics: [XCTApplicationLaunchMetric(), XCTClockMetric()], options: measurementOptions) {
            app.launch()
        }
    }

    @MainActor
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

    @MainActor
    func testFastGridScrollBaseline() {
        // Scroll baselines need photos in the library. The app imports the
        // fixture into its own isolated root through the shared UI-test
        // contract; there is no side channel that writes from this process.
        app.launchArguments += BaseUITestCase.uiTestImportFixtureLaunchArguments(count: 3)
        app.launch()
        let grid = app.scrollViews["nativePhotoGrid"]
        XCTAssertTrue(grid.waitForExistence(timeout: 15),
                      "The fixture import should produce a populated native grid")
        let collection = grid.descendants(matching: .collectionView).firstMatch
        let scrollTarget = collection.waitForExistence(timeout: 4) ? collection : grid

        measure(metrics: interactionMetrics, options: measurementOptions) {
            scrollTarget.click()
            for _ in 0..<8 {
                app.typeKey(.pageDown, modifierFlags: [])
            }
            for _ in 0..<4 {
                app.typeKey(.pageUp, modifierFlags: [])
            }
        }
    }

    @MainActor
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

    @MainActor
    private var interactionMetrics: [XCTMetric] {
        // XCTMemoryMetric includes a per-iteration physical-memory delta that
        // is too noisy for an automated regression signal on macOS. Peak
        // memory remains an Instruments checkpoint; timing and CPU stay in
        // the repeatable Xcode baseline.
        [XCTClockMetric(), XCTCPUMetric()]
    }

    @MainActor
    private var measurementOptions: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    @MainActor
    private func settleSplitView() {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.35))
    }

    @MainActor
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
