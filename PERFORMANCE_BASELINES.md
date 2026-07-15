# Performance Baselines

Performance tests are intentionally opt-in: elapsed time and memory use depend
on the Mac model, power mode, local disk, and Xcode version.  They record a
repeatable baseline in the `.xcresult` instead of imposing one shared absolute
budget on every developer machine.

## Automated baselines

Run the deterministic model/cache scenarios. The suite records separate 1k,
5k, and 20k visible-photo recomputation baselines plus memory-cache lookup:

```sh
IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES=1 xcodebuild test \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS,arch=arm64' \
  -only-testing:ImageGalleryTests/PerformanceBaselineTests
```

Run viewer cold-decode baselines against generated 12 MP, 24 MP, and 48 MP
JPEG source files. Each is decoded only to the 2048 px browsing-preview cap:

```sh
IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES=1 xcodebuild test \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS,arch=arm64' \
  -only-testing:ImageGalleryTests/PhotoViewerPerformanceBaselineTests
```

Run the launch and real split-view interaction scenarios on a logged-in Mac:

```sh
IMAGE_GALLERY_RUN_PERFORMANCE_BASELINES=1 xcodebuild test \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS,arch=arm64' \
  -only-testing:ImageGalleryUITests/PerformanceBaselineTests
```

Use the same machine and release-like build configuration for before/after
comparisons. Record the median of three runs; investigate a regression before
raising a baseline.

## Reference run and acceptance policy

The first reference below is intentionally a *local comparison point*, not a
universal CI budget. It was recorded on 2026-07-15 with macOS 26.5.2,
Xcode 26.6 (17F113), Apple silicon, and five XCTest iterations per scenario.

| Scenario | Stable metrics retained for comparison | Reference result |
| --- | --- | --- |
| UI-test cold launch | Clock monotonic time | 4.742 s average; 2.58% RSD |
| Sidebar hide + show | Clock monotonic time | 0.904 s average; 6.15% RSD |
| Sidebar hide + show | CPU time | 0.104 s average; 3.39% RSD |
| Sidebar hide + show | CPU cycles | 163,882.930 kC average; 2.96% RSD |
| Sidebar hide + show | CPU instructions retired | 246,179.858 kI average; 1.04% RSD |

### Photo viewer decode reference

This reference was recorded in the same 2026-07-15 Apple-silicon session.
The test generates valid JPEG files at each requested pixel dimension outside
the measurement loop; it is a reproducible decode baseline, not a substitute
for an Instruments capture using a user-provided camera photo.

| Source pixels | Browsing preview cap | Clock monotonic average | RSD |
| --- | ---: | ---: | ---: |
| 12 MP (4000 × 3000) | 2048 px | 52.0 ms | 0.49% |
| 24 MP (6000 × 4000) | 2048 px | 41.4 ms | 0.55% |
| 48 MP (8000 × 6000) | 2048 px | 69.0 ms | 0.07% |

The non-monotonic preview measurements are an ImageIO/JPEG codec property of
these generated files, not a promise that larger camera files decode faster.
Compare only the same fixture family on the same Mac; use a supplied camera
photo and Instruments before tuning memory limits or user-visible budgets.

`XCTApplicationLaunchMetric` remains enabled for native instrumentation. Some
local Xcode sessions cannot connect to `MetricMeasurementHelper`; the cold
launch test therefore also records `XCTClockMetric`, which measures the same
`app.launch()` operation and preserves a usable numeric comparison point.

Only compare a metric when all of these conditions hold:

- same machine class, power mode, macOS and Xcode version;
- three clean runs, using the median result;
- relative standard deviation is at most 10%; and
- the scenario's setup and iteration count are unchanged.

Do not use `XCTMemoryMetric` as an automated gate. On the reference sidebar
run its physical-memory delta had 3382.31% RSD, so it is allocator noise rather
than a trustworthy regression signal. Use Instruments to evaluate peak memory,
retained thumbnail payloads, disk I/O, and leaks after a timing or CPU change.

## Cache governance signals

`ThumbnailCache.shared.metrics` reports memory-cache hits, misses, and explicit
evictions. `DiskThumbnailCache.shared.metrics` reports persistent-cache hits,
misses, PNG writes, and bytes reclaimed by LRU trimming. Sample these counters
around a cold launch and a fast scroll; do not treat a cache hit rate alone as a
success if disk writes or memory growth regress.

Call `DiskThumbnailCache.shared.storageStatus()` only at explicit diagnostic
checkpoints: it reports used bytes, configured capacity, and utilization by
walking the cache directory, so it must never run during scrolling.

## Instruments capture

Use the Points of Interest instrument with subsystem
`com.iridescent.ImageGallery` and category `performance`. The app emits:

- `ThumbnailDecode` — ImageIO decode, memory-cache insertion, and disk-cache write.
- `DiskThumbnailRead` / `DiskThumbnailWrite` — persistent-cache hit path and PNG encoding/write.
- `DiskThumbnailTrim` — LRU directory scan and cleanup; it must remain off the main thread.
- `GridSnapshotSync` — SwiftData query snapshot copied into the grid model.
- `BatchRotation` — asynchronous ImageIO orientation rewrite batch.
- `SidebarToggle` — user intent marker used to align the split-view transition.
- `GridHostingContentReload` — a meaningful grid-content replacement inside the AppKit host.
- `ThumbnailPrefetchConfiguration` — visible-region thumbnail work was reconfigured.

For a representative photo library, capture cold launch, first grid render,
fast scrolling, sidebar show/hide, and a 20-photo rotation. During sidebar
show/hide, `GridHostingContentReload` and `ThumbnailPrefetchConfiguration`
should occur only when the column count or the 32 px cell-size layout bucket
changes, never once per animation frame. Compare frame stalls, CPU, I/O, peak
memory, and the intervals above before changing cache or layout policies.
