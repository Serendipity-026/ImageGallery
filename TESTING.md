# Testing

This document covers the three-layer test strategy for ImageGallery,
how to run each layer, and how to add tests in the right place.

> **TL;DR** —
> 1. `./bug-scan.py --check` (Python, gates the PR)
> 2. `xcodebuild ... -only-testing:ImageGalleryTests test` (1800+ Swift Testing unit tests)
> 3. `xcodebuild ... -only-testing:ImageGalleryUITests test` (4 XCUITest smoke flows)
>
> The CI pipeline runs all three in order; any failure blocks merge.

---

## Table of contents

1. [Strategy overview](#strategy-overview)
2. [Layer 1 — `bug-scan.py` (static analysis)](#layer-1--bug-scanpy-static-analysis)
3. [Layer 2 — Swift Testing unit tests](#layer-2--swift-testing-unit-tests)
4. [Layer 3 — XCUITest (smoke e2e)](#layer-3--xcuittest-smoke-e2e)
5. [Test infrastructure](#test-infrastructure)
6. [Adding tests](#adding-tests)
7. [Known weak spots](#known-weak-spots)
8. [Troubleshooting](#troubleshooting)

---

## Strategy overview

ImageGallery uses a **three-layer** test pyramid:

```
         ╱  ╲
        ╱    ╲           Layer 3: XCUITest (4 tests, ~30s)
       ╱ XCUIT╲          Real app launch, real SwiftData, real UI
      ╱────────╲
     ╱          ╲        Layer 2: Swift Testing (50 suites, 1800+ tests, ~1m)
    ╱ Unit tests╲        Pure functions + ViewModels with in-memory fakes
   ╱──────────────╲
  ╱                ╲     Layer 1: bug-scan.py (Python 3, < 5s)
 ╱  static analysis  ╲   Patterns that humans forget: try!, fatalError, print(...)
╱────────────────────╲
```

**Why three layers?** The earlier V3 / V4 era used only XCUITest, which led
to a 177-stale-test debt by V6.12 (each release broke a test that nobody
noticed for 4 versions). The V6.12 → V6.14 refactor introduced the layered
strategy:

- **Static gate first** (cheap, deterministic, runs on Linux in CI) — catches
  regressions that don't need a test.
- **Pure-function unit tests** (fast, debuggable, easy to fix) — cover the
  math (`PhotoStats`, `MultiSelectMath`, `BatchRenameTemplate`, …).
- **XCUITest last** (slow, fragile) — only for the 4 user flows that must
  not regress.

If a unit test can cover something, **write the unit test**. Only add
XCUITest if it's a real user-visible flow.

---

## Layer 1 — `bug-scan.py` (static analysis)

A Python 3 script that scans the production source tree (`ImageGallery/`)
and flags bug patterns. Sits in CI as the first job.

### Run

```bash
./bug-scan.py             # full markdown report to stdout
./bug-scan.py --check     # exit 1 if any HIGH finding (CI gate)
./bug-scan.py --json      # machine-readable
./bug-scan.py --baseline  # write docs/bug-scan-baseline.md
./bug-scan.py --include-tests  # also scan test code
```

The baseline is currently **0 findings**. Any new HIGH finding blocks the PR.

### Patterns checked

| Severity | Pattern | Example |
| --- | --- | --- |
| HIGH | `fatalError` outside `NSCoding` boilerplate | `fatalError("...")` in a non-View |
| HIGH | `try!` outside `Preview` macro or literal regex | `try! ModelContainer(...)` in production path |
| HIGH | Empty `catch { }` block | `} catch { }` with no body |
| HIGH | `print(` / `NSLog(` in production | `print("debug")` in a view body |
| MED | `as!` force cast | `value as! String` |
| MED | Bare `!` force unwrap in production | `let x = someOptional!` |
| MED | `DispatchQueue.main.async` outside `init` | surprise main-thread hop |
| LOW | Magic numbers where tokens exist | `padding(12)` instead of `Spacing.md` |

### False positives

To allow a specific line, add a same-line comment:

```swift
// bug-scan-allow: V6.08 design — SwiftData 完全不可用, fatalError 是最后一道防线
fatalError("ModelContainer 重置后仍失败: \(error)")
```

The script respects `// bug-scan-allow:` and excludes the line.

### Adding a new pattern

Edit the `Pattern(...)` table near the top of `bug-scan.py`. Each pattern
has:

```python
Pattern(
    id = "...",
    severity = "HIGH" | "MED" | "LOW",
    title = "...",
    regex = re.compile(...),
    rationale = "Why this matters",
    allow_in_comment = True | False,
    allow_nscoding = True | False,  # skip NSCoding template
    exclude_paths = ("File.swift",),  # path substrings to skip
)
```

Test it locally with `./bug-scan.py --check` and confirm the new pattern
catches what you expect without false positives.

---

## Layer 2 — Swift Testing unit tests

ImageGallery uses **Swift Testing** (`@Test`, `@Suite`, `#expect`) — Apple's
new testing framework. All unit tests live in `ImageGalleryTests/`.

### Run

```bash
# All unit tests
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryTests \
  test

# A single suite
xcodebuild ... -only-testing:ImageGalleryTests/PhotoStatsTests \
  -only-testing:ImageGalleryTests/RecycleBinServiceTests \
  test

# A single test
xcodebuild ... -only-testing:ImageGalleryTests/PhotoStatsTests/test_trashedFiltersTrashedPhotos \
  test
```

In Xcode: ⌘U runs all; `Product > Test Plan` to scope.

### Layout (68 files, 51 suites)

| Category | Examples | Coverage |
| --- | --- | --- |
| **Pure functions** | `PhotoStatsTests`, `MultiSelectMathTests`, `SelectionStateTests`, `GridLayoutTests`, `MasonryMathTests`, `BatchRenameTemplateTests`, `BatchSetRatingMathTests`, `RatingStarsMathTests`, `MultiSelectMathTests`, `DragReorderMathTests` | Excellent |
| **Enums / settings** | `SortOptionTests`, `FilterStateTests`, `AccentColorTests`, `AppearanceModeTests`, `SidebarSelectionTests`, `UserSettingsTests`, `SettingsCategoryTests` | Excellent |
| **Services** | `RecycleBinServiceTests`, `RecycleBinServiceIntegrationTests`, `RecycleBinErrorPropagationTests`, `PhotoStorageTests`, `ImageLoaderTests`, `ImageImporterErrorTests`, `SaveWithLogErrorTests`, `MarkupServiceTests` (V6.95.0) | Good |
| **ViewModels** | `ContentViewModelInitTests`, `ContentViewModelStateTests`, `ContentViewModelSelectionTests`, `ContentViewModelRecycleBinTests`, `ContentViewModelBatchTests`, `ContentViewModelImportTests`, `ContentViewModelSmokeTests`, `ContentViewModelMiscTests` | Good |
| **Components** | `CategoryRowViewTests`, `PopoverItemFactoryTests`, `OptionListPopoverControllerTests`, `EmptyStateTests`, `ClosureButtonHoverTests`, `PopoverChromeTests`, `FilterPopover*` | Good |
| **Schema** | `ImageGallerySchemaTests` | Good |
| **Design tokens** | `DesignTokensP5Tests`, `SidebarStyleTests`, `ThumbnailLayoutModeTests` | Good |
| **i18n** | `CopyNewKeyTests`, `ToastInfoTests`, `PhotoStatsSnapshotTests` | Good |
| **A11y / W2E** | `Wave1A11yCrashTests`, `Wave2ElevationTests` | OK |
| **Regression** | `KeyboardShortcutRoutingTests`, `UndoManagerFocusedValueKeyTests`, `FilterUnifiedPopoverResizeTests`, `FilterUnifiedPopoverInitialStateTests`, `PhotoIsFavoriteComputedTests`, `PhotoOrientationTests`, `PhotoSearchTests`, `GridViewModelCacheTests`, `GridViewModelRecordRecentSearchTests` | Good |

### Test isolation pattern

Tests that touch `UserSettings` use **`FakeUserDefaults`** (`ImageGalleryTests/FakeUserDefaults.swift`) to avoid hitting `cfprefsd` — the macOS preferences daemon that crashes under parallel test load.

```swift
@MainActor
@Suite(.serialized)  // V6.19.6: force serial, avoid ModelContainer parallel race
struct ContentViewModelStateTests {

    @MainActor
    private static let isolatedDefaults = FakeUserDefaults()

    private static func isolatedModel() -> ContentViewModel {
        // Cleanup: 删所有 UserSettings 读过的 key, 强制走 field default
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
    }

    @Test
    func selection_canBeReplaced() {
        let model = Self.isolatedModel()
        let id = UUID()
        model.grid.selection = model.grid.selection.selectingSingle(id)
        #expect(model.grid.selection.singleSelectedID == id)
    }
}
```

Key conventions:

- `@MainActor` on the suite if it touches `@MainActor` types
- `@Suite(.serialized)` if the suite creates a `ModelContainer` (V6.19.6
  rule — Swift Testing parallel runs used to crash on shared `cfprefsd`)
- `static let isolatedDefaults = FakeUserDefaults()` — share one stub per suite
- Explicit cleanup before each `@Test` (not after) — the rule is "start clean"

### Pure-function pattern (the easy 80%)

The codebase deliberately factors **stateless business logic** into
`enum FooMath` (or `enum FooStats`) with `static func` so it's trivially
testable. When adding new logic, follow this pattern:

```swift
// Models/SortOption.swift
enum SortOption: String, CaseIterable {
    case importedAtDesc
    case filenameAsc
    // …

    func apply(to photos: [Photo]) -> [Photo] {
        switch self {
        case .importedAtDesc: return photos.sorted { $0.importedAt > $1.importedAt }
        case .filenameAsc:    return photos.sorted { $0.filename < $1.filename }
        // …
        }
    }
}
```

Test:

```swift
// ImageGalleryTests/SortOptionTests.swift
@Test func importedAtDesc_sortsNewestFirst() {
    let photos = makePhotos(dates: [.now, .now.addingTimeInterval(-3600), .now.addingTimeInterval(-7200)])
    let result = SortOption.importedAtDesc.apply(to: photos)
    #expect(result.first?.importedAt == .now)
}

@Test func filenameAsc_sortsAlphabetically() {
    let photos = makePhotos(names: ["c.jpg", "a.jpg", "b.jpg"])
    let result = SortOption.filenameAsc.apply(to: photos)
    #expect(result.map(\.filename) == ["a.jpg", "b.jpg", "c.jpg"])
}
```

**Why this pattern matters**: `SortOption.apply` was previously tangled
into `PhotoGridView` and untestable; the V3.5 refactor split it out and
gained a 7-test suite. Subsequent bug fixes (V3.5.18) shipped with
regression coverage for free.

### ViewModel test pattern

```swift
@MainActor
struct ContentViewModelImportTests {

    @Test
    func importSingleFile_appendsToLibrary() throws {
        let ctx = try makeInMemoryContext()  // SwiftData in-memory
        let model = ContentViewModel(settings: UserSettings(defaults: FakeUserDefaults()))
        model.modelContext = ctx

        let url = makeTempImage(name: "test.jpg")
        let importer = ImageImporter(modelContext: ctx, folder: nil)
        let result = importer.importURLs([url])

        #expect(result.inserted == 1)
        #expect(result.failures.isEmpty)
        let fetched = try ctx.fetch(FetchDescriptor<Photo>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.filename == "test.jpg")
    }
}
```

Use the in-memory `ModelContainer` (see `makeInMemoryContext()` in
`ImageGalleryTests/ContentViewModel*Tests.swift`) for SwiftData tests.

### @Suite conventions

| Tag | When to use |
| --- | --- |
| `@Suite(.serialized)` | Any suite that creates `ModelContainer` (Swift Testing parallel races on `cfprefsd`) |
| `@MainActor` on suite | Any suite that touches `@MainActor` types (ViewModels, `ImageGalleryUndoManager`) |
| No tags | Pure-function suites that read no shared state |

---

## Layer 3 — XCUITest (smoke e2e)

The XCUITest target is intentionally **minimal** — 1 base class + 4 smoke
tests. We added more in V6.22.10, then deliberately rolled back to 4
because flaky UI tests blocked release.

### Run

```bash
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryUITests \
  test
```

### Layout (4 files + 1 base + 1 fixture)

```
ImageGalleryUITests/
├── BaseUITestCase.swift              # setUp/tearDown + launch arg injection
├── ImportTest.swift                  # V6.22.10 — launch arg bypass NSOpenPanel
├── SelectionAndDeleteTest.swift      # V6.22.10 — tap + ⌫ + confirm
├── UndoTest.swift                    # V6.22.10 — delete + ⌘Z
└── Resources/
    └── test-fixtures/
        └── sample-photo.png          # 1×1 PNG, import source
```

### Test flow: `BaseUITestCase`

```swift
class BaseUITestCase: XCTestCase {
    var app: XCUIApplication!

    /// Override in subclass to add launch args (e.g. `-uitest-import-dir`).
    class var uitestLaunchArguments: [String] { [] }

    override func setUp() {
        super.setUp()
        continueAfterFailure = false  // V6.22.10: fail fast, no continue

        app = XCUIApplication(bundleIdentifier: "com.iridescent.ImageGallery")
        app.launchArguments += [
            "-uitest-reset-all",        // clear UserDefaults
            "-uitest-reset-store",      // V6.94.0: clear SwiftData store
            "-AppleLanguages", "(en)",
            "-AppleLocale", "en_US@currency=USD",
        ]
        app.launchArguments += Self.uitestLaunchArguments
        app.launch()
    }

    override func tearDown() {
        wipePhotoStorage()  // remove imported test photos
        super.tearDown()
    }
}
```

### Why 4 tests, not 40?

V6.22.10 originally added 5 tests. We deleted 1 (`AppLaunchTest`'s
`onboarding` check) in V6.70 when the onboarding was removed. We then
trimmed `ImportTest`, `SelectionAndDeleteTest`, `UndoTest` to the
minimum assertion count to keep the suite < 30s.

**The rule**: if a regression can be caught by a unit test, write the
unit test. XCUITest is the **last** line of defense, not the first.

### Launch arg conventions

| Arg | Effect | Set by |
| --- | --- | --- |
| `-uitest-reset-all` | Clear `UserDefaults` (full app reset) | `BaseUITestCase` |
| `-uitest-reset-store` | Delete SwiftData `.store`, `.store-shm`, `.store-wal` | `BaseUITestCase` (V6.94.0) |
| `-uitest-import-dir <path>` | Auto-import the directory at app launch | Subclass override |
| `-AppleLanguages (en)` | Force English locale for predictable assertions | `BaseUITestCase` |

The app reads these in `AppDelegate.applicationWillFinishLaunching` (so
they run **before** `ImageGalleryApp.init`) and in
`ContentView+Lifecycle.swift` `.task` (for the auto-import flow).

### Adding a new XCUITest

1. Override `uitestLaunchArguments` in your subclass if you need to seed data.
2. Use `app.collectionViews.cells.element(boundBy: 0).waitForExistence(timeout: 10)`
   — never use `sleep` or fixed delays.
3. Assert on the **minimal** user-visible result. Don't poke at `XCUIApplication`
   internals beyond the test's scope.
4. If the test ever flakes in CI, **delete it** and add a unit test instead.

---

## Test infrastructure

| File | Purpose |
| --- | --- |
| `ImageGalleryTests/FakeUserDefaults.swift` | In-memory `UserDefaults` (avoids `cfprefsd` race) |
| `ImageGalleryUITests/BaseUITestCase.swift` | setUp/tearDown + launch arg injection |
| `ImageGalleryUITests/Resources/test-fixtures/sample-photo.png` | 1×1 PNG for import tests |
| `bug-scan.py` | Python static analyzer (Layer 1) |
| `docs/bug-scan-baseline.md` | Auto-generated baseline (currently 0 findings) |
| `.github/workflows/test.yml` | CI pipeline (4 jobs: bug-scan → build → test → uitest) |

---

## Adding tests

### Decision tree

```
Is the logic a pure function (no SwiftData / UI / IO)?
  ├─ Yes → ImageGalleryTests/<Concept>Tests.swift, pure function
  └─ No
     ├─ Does it touch SwiftData?
     │  └─ Use makeInMemoryContext() in ImageGalleryTests
     ├─ Does it touch UserDefaults / UserSettings?
     │  └─ Use FakeUserDefaults
     ├─ Does it touch the file system?
     │  └─ Use a temp dir under /tmp or NSTemporaryDirectory
     └─ Is it a user-visible flow that must not regress?
        └─ XCUITest (last resort)
```

### Conventions

- **Naming**: `test_<thing>_<expectedBehavior>` (Swift Testing) or
  `test<Thing><Behavior>` (XCTest, legacy).
- **One `@Test` per assertion cluster** — don't test 10 things in one
  function.
- **No shared state between tests** — use `setUp()` / `static let
  isolatedX` to ensure isolation.
- **No real network, no real disk outside `/tmp`**.
- **No flakiness tolerance** — if a test flakes twice, rewrite it or
  delete it.

---

## Known weak spots

These are documented gaps in test coverage. Patches welcome.

| Area | Gap | Mitigation |
| --- | --- | --- |
| `MarkupService.compose` | **V6.95.0 fixed** — `MarkupServiceTests.swift` covers nil / invalid / empty / pen / eraser / marker / roundtrip (8 cases) | — |
| `CrashReporter` signal handlers | No test (process-level C handlers) | Hard to test in unit context; XCUITest could fork |
| `ThumbnailCache` concurrency | No stress test | Add a `TaskGroup`-driven test that hammers `get`/`set`/`invalidate` from 8 concurrent tasks |
| `WindowAccessor` / `AppDelegate` window frame | No test | Hard to unit test; would need a UI harness |
| `ImageGalleryApp.commands` menu wiring | No test | XCUITest `XCUIApplication.menuBars` |
| `MainSplitView` toolbar | No visual test | Snapshot tests (P2 future) |
| `PhotoGridLayoutView` rendering | No snapshot test | Add `swift-snapshot-testing` package (would need dependency review) |

---

## Troubleshooting

### `bug-scan.py --check` returns 1 even though I didn't change anything

Either the `bug-scan.py` patterns were updated, or a `git pull` brought in
new findings. Run `./bug-scan.py` to see the markdown report, then either
fix or annotate with `// bug-scan-allow:`.

### Unit test fails in CI but passes locally

Most common cause: the test uses the real `UserDefaults.standard` instead
of `FakeUserDefaults`. The CI runner has different preferences state, so
the test sees different values. Wrap the suite in `FakeUserDefaults`.

### XCUITest times out at 10s

The CI Mac runner is slow. Bump `timeout` to 10–15s for cell-existence
checks. Never use `sleep` — always `waitForExistence(timeout:)`.

### `xcodebuild` license prompt

```bash
sudo xcodebuild -license
```

### Swift Testing test not found

Make sure the test is annotated with `@Test`, the file is in the
`ImageGalleryTests` target, and the suite isn't accidentally `@Suite(.disabled)`.

---

## CI pipeline

`.github/workflows/test.yml` defines 4 jobs:

```
bug-scan (ubuntu, 2 min)
  └─ ./bug-scan.py --check → upload report on failure

build (macos-latest, 10 min)
  └─ xcodebuild build with DerivedData cache

test (macos-latest, 15 min) needs=build
  └─ xcodebuild -only-testing:ImageGalleryTests test

uitest (macos-latest, 20 min) needs=build
  └─ xcodebuild -only-testing:ImageGalleryUITests test
```

`needs=build` reuses the `DerivedData` cache (keyed on `pbxproj` hash) so
test jobs run in < 3 min on a hit.

PR merge is blocked if `bug-scan` or `build` fails. `test` and `uitest`
failures upload `xcresult` artifacts but were deliberately *not* merged
blockers during the V6.12 → V6.14 stale-test recovery period. Both are
now (V6.22) treated as blockers again.
