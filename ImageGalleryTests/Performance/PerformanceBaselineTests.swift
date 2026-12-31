import AppKit
import XCTest
@testable import ImageGallery

/// Machine-dependent measurements for the paths that dominate a large library.
///
/// These tests are opt-in so normal correctness CI does not compare timings
/// across heterogeneous runners. Run them with
/// `IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES=1` and let Xcode record the
/// resulting baseline in the test report.
nonisolated final class PerformanceBaselineTests: XCTestCase {
    private static let enabledEnvironmentKey = "IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES"

    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment[Self.enabledEnvironmentKey] == "1",
            "Performance baselines are opt-in; set \(Self.enabledEnvironmentKey)=1 to run them."
        )
    }

    @MainActor func testVisiblePhotosRecomputationAt1kBaseline() {
        measureVisiblePhotosRecomputation(count: 1_000)
    }

    @MainActor func testVisiblePhotosRecomputationAt5kBaseline() {
        measureVisiblePhotosRecomputation(count: 5_000)
    }

    @MainActor func testVisiblePhotosRecomputationAt20kBaseline() {
        measureVisiblePhotosRecomputation(count: 20_000)
    }

    @MainActor func testVisiblePhotosRecomputationAt50kBaseline() {
        measureVisiblePhotosRecomputation(count: 50_000)
    }

    @MainActor func testSearchFilterAt50kBaseline() {
        let defaults = FakeUserDefaults()
        let model = ContentViewModel(settings: UserSettings(defaults: defaults))
        let photos = makePhotos(count: 50_000)
        model.grid.replaceAllPhotos(photos)
        model.grid.setSearchTextImmediately("performance-49995 rating:>=4")

        measure(metrics: performanceMetrics, options: measurementOptions) {
            model.grid.invalidatePhotoData()
            XCTAssertEqual(model.grid.visiblePhotos.map(\.filename), ["performance-49995.jpg"])
        }
    }

    @MainActor func testGridDataMapAt50kBaseline() {
        let photos = makePhotos(count: 50_000)

        measure(metrics: performanceMetrics, options: measurementOptions) {
            let map = NativePhotoGridDataMap(photos: photos)
            XCTAssertEqual(map.orderedIDs.count, photos.count)
            XCTAssertEqual(map.orderedIDs[25_000], photos[25_000].id)
        }
    }

    @MainActor private func measureVisiblePhotosRecomputation(count: Int) {
        let defaults = FakeUserDefaults()
        let model = ContentViewModel(settings: UserSettings(defaults: defaults))
        let photos = makePhotos(count: count)
        model.grid.replaceAllPhotos(photos)

        measure(metrics: performanceMetrics, options: measurementOptions) {
            model.grid.invalidatePhotoData()
            XCTAssertEqual(model.grid.visiblePhotos.count, photos.count)
        }
    }

    @MainActor func testThumbnailMemoryCacheLookupBaseline() {
        let image = NSImage(size: NSSize(width: 32, height: 32))
        let urls = (0..<2_000).map { index in
            URL(fileURLWithPath: "/tmp/performance-thumbnail-\(index).jpg")
        }
        // Measure 2,000 resident lookups in isolation. The production cache
        // evicts at 1,500 entries and must not be cleared by this benchmark.
        let cache = ThumbnailCache(countLimit: urls.count, observesMemoryPressure: false)
        for url in urls {
            cache.set(image, url: url, maxPixelSize: 256, cost: 4_096)
        }

        measure(metrics: performanceMetrics, options: measurementOptions) {
            for url in urls {
                XCTAssertNotNil(cache.get(url: url, maxPixelSize: 256))
            }
        }
    }

    @MainActor private var performanceMetrics: [XCTMetric] {
        // Physical-memory deltas fluctuate with the host allocator and are
        // not a stable cross-run gate. Capture peak-memory changes through
        // Instruments when investigating a timing or CPU regression.
        [XCTClockMetric(), XCTCPUMetric()]
    }

    @MainActor private var measurementOptions: XCTMeasureOptions {
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        return options
    }

    @MainActor private func makePhotos(count: Int) -> [Photo] {
        (0..<count).map { index in
            let photo = Photo(
                filename: String(format: "performance-%05d.jpg", index),
                fileURL: URL(fileURLWithPath: "/tmp/performance-\(index).jpg"),
                fileSize: 1_024,
                width: 1_920,
                height: 1_080
            )
            photo.rating = index.isMultiple(of: 5) ? 5 : 0
            return photo
        }
    }
}
