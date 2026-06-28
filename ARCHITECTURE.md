# Architecture

This document describes how ImageGallery is built, why it is built that way,
and the constraints new contributors must respect.

> **Read time**: ~20 minutes. The project is intentionally small enough to
> fit in your head — once you understand the sub-model layout (V6.28) and
> the design token system (V6.40+), 80% of the code reads itself.

---

## Table of contents

1. [Goals and non-goals](#goals-and-non-goals)
2. [High-level structure](#high-level-structure)
3. [Sub-model layout (V6.28)](#sub-model-layout-v628)
4. [State management](#state-management)
5. [Data layer (SwiftData)](#data-layer-swiftdata)
6. [UI layer (SwiftUI + AppKit)](#ui-layer-swiftui--appkit)
7. [Design token system](#design-token-system)
8. [Cross-cutting: undo / crash / logging](#cross-cutting-undo--crash--logging)
9. [Performance characteristics](#performance-characteristics)
10. [Migration discipline](#migration-discipline)
11. [Architecture decision records](#architecture-decision-records)

---

## Goals and non-goals

### Goals
- **Photos.app parity** for the 80% case (browse / organize / batch ops / markup)
- **Zero third-party dependencies** for build reproducibility and notarization simplicity
- **Single-window, single-document** mental model (no multi-window state to sync)
- **Sub-100ms responsiveness** on every user action (import / delete / filter)
- **1800+ unit tests as the safety net** for a 600-commit, single-author codebase

### Non-goals (deliberately out of scope)
- iCloud sync, sharing, collaboration
- Video / Live Photo playback
- ML / face recognition / scene classification
- RAW editing (only EXIF rotate + markup)
- Multi-window (current single-window model is part of the contract)
- macOS App Store distribution (notary + DMG only for now)

---

## High-level structure

```
┌───────────────────────────────────────────────────────────────┐
│                    macOS Window (NSScreen)                    │
│  ┌─────────────────────────────────────────────────────────┐  │
│  │ ImageGalleryApp.swift  (@main, NSApplicationDelegate)   │  │
│  │  ├─ ModelContainer  (SwiftData V3, Application Support) │  │
│  │  ├─ sharedSettings   (single @State UserSettings)       │  │
│  │  └─ AppDelegate      (window frame persistence)         │  │
│  └─────────────────────────────────────────────────────────┘  │
│                              ▼                                 │
│  ┌──────────────────── ContentView ───────────────────────┐   │
│  │  .task: modelContext + @Query caches → model.grid       │   │
│  │  ZStack { mainLayout; toast overlay; immersive overlay }│   │
│  └─────────────────────────────────────────────────────────┘   │
│           ▼              ▼                ▼                   │
│   ┌──────────┐   ┌─────────────┐  ┌─────────────────┐         │
│   │ Sidebar  │   │ Grid / List │  │ Detail Pane     │         │
│   │ (.leading)  │ (.content)   │  │ (.detail)       │         │
│   └──────────┘   └─────────────┘  └─────────────────┘         │
│                                                               │
│   ┌─────────────────────────────────────────────────────┐    │
│   │ ContentViewModel (@MainActor @Observable)            │    │
│   │  ├─ settings: UserSettings (shared)                  │    │
│   │  ├─ grid:    GridViewModel     ── selection / search │    │
│   │  ├─ importVM: ImportViewModel  ── import / dedup     │    │
│   │  └─ windowVM: WindowViewModel  ── toolbar bridge     │    │
│   │  Core: sidebarSelection, filterState, toastQueue, …  │    │
│   └─────────────────────────────────────────────────────┘    │
└───────────────────────────────────────────────────────────────┘
                              │
              ┌───────────────┼───────────────┐
              ▼               ▼               ▼
        ┌──────────┐   ┌──────────┐   ┌──────────────┐
        │ Services │   │  Models  │   │ DesignTokens │
        │          │   │ (@Model) │   │   + Copy     │
        │ PhotoSto-│   │  Photo   │   │ (i18n strings)
        │ rage     │   │  Folder  │   └──────────────┘
        │ Recycle- │   │  Tag     │
        │ BinServ  │   │  Smart-  │
        │ CrashRep │   │  Folder  │
        └──────────┘   └──────────┘
```

---

## Sub-model layout (V6.28)

Before V6.28, `ContentViewModel` was **1456 lines** with all 30+ state
fields and 50+ methods. The single-class layout scaled badly:

- 1800+ unit tests slowed because every test had to construct the whole
  graph even for a single field assertion
- `@Observable`'s change graph included every field, so unrelated writes
  triggered unrelated view updates
- `ToolbarController.shared.onXxx` closures captured the full model —
  12 separate `[self]` capture chains, hard to debug

V6.28 split the monolith into **4 sub-models**, each ~150–900 lines, with
**weak back-references** for cross-cutting access:

```
ContentViewModel
  ├─ settings: UserSettings      (shared, passed by reference)
  ├─ grid:    GridViewModel      (selection / visiblePhotos / batch ops)
  ├─ importVM: ImportViewModel   (startImport / handleDrop / dedup)
  └─ windowVM: WindowViewModel   (currently near-empty after V6.74)
```

### Why `@Observable` and not `ObservableObject`

`@Observable` (macOS 14+) provides **fine-grained observation**:

- A `view.field` read in a body only subscribes to `field`, not the whole
  class
- This is how `V6.38.0` achieved the `visiblePhotos` cache without
  re-running `PhotoStats.filtered(...)` for every body re-render

We use **`@State` + `@Observable` shadow pattern** (V5.52) inside views:

```swift
@State private var model: ContentViewModel   // owned by view, lives for view's lifetime

var body: some View {
    let bindable = Bindable(model)
    let bindableGrid = Bindable(model.grid)
    // …
    Text(model.grid.currentViewTitle)        // observation: currentViewTitle only
}
```

**Avoid** `@ObservedObject` — it observes the whole class and re-runs
every `body` on any field change.

### Why weak back-references

`GridViewModel` needs to read `model.sidebarSelection` (Core), but
`ContentViewModel` owns `grid` strongly. To break the retain cycle:

```swift
@MainActor
@Observable
final class GridViewModel {
    @ObservationIgnored weak var core: ContentViewModel?
    @ObservationIgnored let settings: UserSettings
    @ObservationIgnored let undoManager: ImageGalleryUndoManager

    var sidebarSelection: SidebarSelection? { core?.sidebarSelection }
}
```

The weak `core` is set by `ContentViewModel.init` after both objects
exist. Accessing `core?.X` is safe at any time; the `?` chains to nil if
the parent is deallocated.

### Cross-sub-model calls

The pattern is **`enqueueToastHandler` closure injection** (V6.28.1):

```swift
// In GridViewModel
@ObservationIgnored
var enqueueToastHandler: (String, ToastView.ToastType, ToastInfo.Duration, (() -> Void)?) -> Void = { _, _, _, _ in }

// In ContentViewModel.init
self.wireToastHandler { [weak self] message, type, duration, undoAction in
    self?.enqueueToast(message, type: type, duration: duration, undoAction: undoAction)
}
```

This avoids a circular `grid -> core -> grid` chain and makes each
sub-model individually testable with a fake handler.

---

## State management

### Single source of truth per concern

| Concern | Owner | Read by | Written by |
| --- | --- | --- | --- |
| `selection` | `model.grid.selection` | grid, detail, marquee | tap, shift-click, ⌘A, escape |
| `searchText` | `model.grid.searchText` | sidebar, main, filter bar | `MainSplitView.searchable` |
| `sidebarSelection` | `model.sidebarSelection` | sidebar, grid, filter | sidebar row click |
| `filterState` | `model.filterState` | grid (pre-filter), `ActiveFiltersBar` | filter popover |
| `visiblePhotos` | computed (cached V6.38.0) | grid, list, timeline, detail, status bar | (derived) |
| `thumbnailSize` | `settings.thumbnailSize` | slider, grid (cell width) | slider, ⌘+, ⌘- |
| `viewMode` | `settings.viewModeRaw` | grid vs list vs timeline, layout mode | view popover |
| `accentColor` | `settings.accentColorID` | tint, ⓘ icon | Settings → Accent |
| `appearanceMode` | `settings.appearanceMode` | `.preferredColorScheme` | Settings → Appearance |
| `toastQueue` | `model.toastQueue` | `MainLayoutView` overlay | `enqueueToast` (everywhere) |
| `undoManager` | `model.undoManager` | Edit menu, toast, detail | `registerAction` (operations) |

**Rule**: never duplicate one of these into a view-local `@State`. It
breaks the single-source-of-truth guarantee and causes stale-render
bugs (the V3.6 era had 6 of these, removed over V6.74 – V6.77).

### Cache invalidation pattern (V6.38.0)

Heavy computed properties (e.g. `visiblePhotos`) use a `Hasher`-keyed
cache:

```swift
@ObservationIgnored private var cachedVisiblePhotos: [Photo] = []
@ObservationIgnored private var cachedVisibleKey: Int = 0
@ObservationIgnored private var visibleCacheValid: Bool = false

var visiblePhotos: [Photo] {
    let key = visiblePhotosCacheKey()      // hash of all filter inputs
    if visibleCacheValid && key == cachedVisibleKey {
        return cachedVisiblePhotos         // O(1) hit
    }
    let computed = PhotoStats.filtered(allPhotos, …)   // O(n) miss
    cachedVisiblePhotos = computed
    cachedVisibleKey = key
    visibleCacheValid = true
    return computed
}

private func visiblePhotosCacheKey() -> Int {
    var hasher = Hasher()
    hasher.combine(allPhotos.count)
    hasher.combine(currentFolder?.id)
    hasher.combine(searchText)
    hasher.combine(sortOption.rawValue)
    hasher.combine(core?.filterState.folders)
    // …
    return hasher.finalize()
}
```

`Hasher` is per-process randomized, so the int is not stable across runs —
that's fine, we only compare within one process lifetime.

The pattern repeats for:
- `resolvedSingle` (V6.38.2)
- `selectedPhotosInVisible` (V6.38.1)
- `libraryStats` (V6.20.0)
- `currentFolder` / `currentTag` / `currentSmartFolder` (V6.38.0)

### Notification routing

For menu items (which can't hold `Binding`) and cross-view updates
(e.g. Edit > Speech → speak selection), we use **`NotificationCenter`
custom names** declared in `ImageGalleryApp.swift`:

```swift
extension Notification.Name {
    static let showBatchRenameSheet   = Notification.Name("…")
    static let shareRequested          = Notification.Name("…")
    static let newFolderRequested      = Notification.Name("…")
    static let speakRequested          = Notification.Name("…")
    static let quickLookRequested      = Notification.Name("…")
    static let navigatePrevRequested   = Notification.Name("…")
    static let navigateNextRequested   = Notification.Name("…")
    static let emptyTrashRequested     = Notification.Name("…")
    static let markupRequested         = Notification.Name("…")
}
```

Each is **posted once**, **received once** in `ContentView+Lifecycle`
`.onReceive`. This pattern replaced the V3-era `ToolbarController.shared.onXxx?()`
nil-closure dead path (V6.74.0).

---

## Data layer (SwiftData)

### Schema versions

```
V1 (V3.6.7) — Photo, Folder, Tag
V2 (P4.1)   — + SmartFolder
V3 (V6.94.1) — + Photo.markupData: Data?   (P0 #3 Markup)
```

We deliberately did **not** open a V4 schema for `isFavoriteComputed`
(V6.75) — the runtime `@Model` field set is allowed to differ from the
schema's field set. Removing the stored `isFavorite` field requires raw
SQL `ALTER TABLE DROP COLUMN`, which we deferred. The stored field
remains as a 1-byte-per-row no-op for V2 schema compatibility.

### Migration plan

`Models/ImageGalleryMigrationPlan.swift` declares **lightweight only**:

```swift
static var stages: [MigrationStage] {
    [
        .lightweight(fromVersion: ImageGallerySchemaV1.self,
                     toVersion: ImageGallerySchemaV2.self),
        .lightweight(fromVersion: ImageGallerySchemaV2.self,
                     toVersion: ImageGallerySchemaV3.self),
    ]
}
```

**Why lightweight only**: the V6.68 / V6.75 attempts at custom migration
stages (closures that run arbitrary code) repeatedly crashed production
upgrades because the closures run inside the SQLite open transaction.
Lightweight migrations are just `ALTER TABLE ADD COLUMN` — atomic, safe,
boring.

### Corruption auto-reset (V6.08 + V6.94.0)

If the SQLite store is corrupt (sandbox-disable / disk full / schema
mismatch on a downgrade), `ImageGalleryApp.init` does:

```swift
do {
    modelContainer = try ModelContainer(...)
} catch {
    Logger.error("ModelContainer 启动失败, 尝试重置 store: \(error)")
    try? FileManager.default.removeItem(at: config.url)        // delete .store
    try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
    try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
    do {
        modelContainer = try ModelContainer(...)               // retry
    } catch {
        fatalError("ModelContainer 重置后仍失败: …")           // OS-level unavailable
    }
}
```

The `.store-shm` and `.store-wal` deletion was added in V6.94.0 because
the original V6.08 reset left the SQLite WAL files locked, and the
retry hit "file in use".

### Save / fetch conventions

**Never** call `try? modelContext.save()` or `(try? …).first` — silent
data loss. Always:

```swift
modelContext.saveWithLog()                  // returns Bool, logs failures
modelContext.saveWithLog { error in … }    // + onError callback for UI
modelContext.fetchFirst(Photo.self, predicate: #Predicate { … })  // returns nil + logs on failure
```

`saveWithLog` and `fetchFirst` are defined in `SwiftDataLogging.swift`.

### Threading

All `ModelContext` reads/writes happen on `@MainActor`. Background work
(SHA256 hashing in import) goes through `Task.detached` + actor isolation
and never touches the `ModelContext` directly — results are returned to
`MainActor` and the photo rows are inserted there.

---

## UI layer (SwiftUI + AppKit)

### Layout: `NavigationSplitView`

`ContentView` is a `NavigationSplitView` with three columns:

```
NavigationSplitView {
    sidebar (160-320 pt)
} content: {
    center (≥ 400 pt, fills available)
} detail: {
    detail pane (340-480 pt, can be hidden via ⌘I)
}
```

Inside `MainLayoutView`, an additional `VStack` adds the optional path
bar (currently disabled) and the toast / immersive overlays via
`.overlay(alignment: .top)`.

### Toolbar: SwiftUI `.toolbar` (V6.74)

Before V6.74: AppKit `NSToolbar` with `ToolbarController.swift` (1500
lines of imperative setup). After V6.74: pure SwiftUI:

```swift
MainSplitView { … }
.toolbar {
    ToolbarItem { Button { onExport() } label: { … } }
    ToolbarItem { Button { onDelete() } label: { … }.disabled(selectionEmpty) }
    ToolbarItem { Button { onQuickLook() } label: { … }.disabled(selectionEmpty || !selectionSingle) }
    // … 9 items total
    ToolbarItem { Picker("Sort", selection: $sortOption) { … } }
    ToolbarItem { Slider(value: $thumbnailSize, in: 100…400) { … } }
    ToolbarItem { Button { onImport() } label: { … } }
}
.searchable(text: $searchText, placement: .toolbar, prompt: "Search")
.onSubmit(of: .search) { onSearchSubmit(searchText) }
```

Removed in V6.74: the entire `ToolbarController.swift` (1500 LOC),
`configureNSToolbar(window:)` (140 LOC), `TitlebarAccessoryController`
(180 LOC), and 7 `V4.7.x` exploratory commits that all failed.

### View body decomposition

Swift's type-check time spikes non-linearly around 200 body lines. The
project decomposes large views into:

1. **`@ViewBuilder` computed properties** on the view itself:
   ```swift
   private var toolbarContent: some View { … }    // 9 ToolbarItems
   ```
2. **Sub-views in the same file** (private `struct`):
   ```swift
   private struct PhotoCellContent: View { … }   // V6.17.2 sub-view
   ```
3. **Extension files** for cross-cutting modifiers:
   - `Views/ContentView+Lifecycle.swift` — 40+ body modifiers packaged
   - `Views/ContentView+GridInput.swift` — keyboard handling
   - `Views/ContentView+BatchDialogs.swift` — 4 dialogs
   - `Views/ContentView+ToolbarSync.swift` — (was NSToolbar bridge, deleted V6.74)

### Cell rendering pipeline

```
PhotoGridView
  └─ masonryRowsView (computes rows from photos)
       └─ PhotoGridLayoutView (LazyVStack)
            └─ PhotoRowView (HStack of cells)
                 └─ PhotoThumbnailView (single cell)
                      └─ PhotoCellContent (sub-view, V6.17.2)
                           ├─ async ImageLoader.loadImageAsync
                           ├─ conditional .draggable
                           └─ CellContextMenuModifier
```

Each layer has **one** responsibility; layers are connected by closure
parameters (no shared state).

### Marquee selection (V6.17.0)

The Photos.app-style box-select is built on a **named coordinate space**:

```swift
extension NamedCoordinateSpace {
    static let photoGrid = Self.named("com.iridescent.ImageGallery.photoGrid")
}

ScrollView(.vertical, …) { … }
    .coordinateSpace(name: .photoGrid)
    .gesture(marqueeSelectionGesture(…, cellFrames))
```

The gesture's `DragGesture(coordinateSpace: .named("…"))` and the cell
`CellFrame` records share the same coordinate space, so hit-testing
"rect contains cell center" works regardless of scroll position.

A 4-pt `minimumDistance` threshold prevents the gesture from fighting
with the cell's `.draggable` modifier (V6.22.8 fix — restoring
`isStartOnSelectedCell` Photos.app logic).

### Markup (V6.94.1)

PencilKit's `PKCanvasView` is iOS-only. We use a custom
`NSView` + `NSBezierPath` + plist-serialization stack:

```
MarkupSheet (SwiftUI)
  └─ CanvasViewRepresentable (NSViewControllerRepresentable)
       └─ MarkupCanvasViewController
            └─ MarkupCanvasView (NSView, mouseDown / mouseDragged / mouseUp)
                 ├─ paths: [MarkupPath]                  (in-memory)
                 ├─ serializeToData() → plist            (save)
                 ├─ loadFromData() → [MarkupPath]         (load)
                 └─ MarkupService.compose(image, markupData)  (render)
```

The composed image is plist-serialized into `Photo.markupData: Data?`
(no @Attribute(.externalStorage) — the plist is small, main SQLite is
fine). On display, `ImmersivePhotoView` and `DetailView` call
`MarkupService.compose` to overlay the strokes.

**V6.95.0 fix — eraser `.clear` compositing**: The eraser tool was
painting white (which only covered the underlying strokes visually on
light backgrounds). Both `MarkupCanvasView.draw` and `MarkupService.compose`
now wrap the eraser stroke in `NSGraphicsContext.saveGraphicsState()` /
`setCompositingOperation(.clear)` / `restoreGraphicsState()`, truly
clearing pixels in both the live canvas and the persisted image.

---

## Design token system

All visual constants live in `DesignTokens.swift` (7 enum families):

| Family | Members | Purpose |
| --- | --- | --- |
| `Spacing` | `xxs xs sm md lg xl xxl` + 3 aliases | All padding, gaps, margins |
| `Radius` | `sm md lg thumb xs appIcon` | Corner radii (cell, app icon, etc.) |
| `Surface` | `canvas panel elevated divider` + semantic colors | Light / dark adaptive surface colors |
| `Typography` | `body caption title detailCount …` | Font sizes / weights |
| `Elevation` | `subtle prominent dramatic` | Shadow + blur radii |
| `Animations` | `quick standard medium springGentle` | SwiftUI animation curves |
| `IconNames` | `folder tag checkmark squareAndArrowUp` | Centralized SF Symbol names |
| `Palette` | `destructive warningOrange favorite` | Semantic accent colors |
| `WindowModeMetrics` | `viewerImagePadding immersiveTop…` | Immersive viewer layout |
| `SearchFieldMetrics` | `…` | Search field layout |
| `SheetMetrics` | `standardWidth standardHeight` | Sheet dimensions |

### Why enums (not struct constants)

```swift
enum Spacing {
    static let md: CGFloat = 12
}
```

vs.

```swift
struct Spacing {
    let md: CGFloat = 12
}
```

The `enum` form is a **namespace** (no instance to create) and supports
the `Spacing.md` access pattern. `static let` is the only storage mode.

### When to add a new token

If you find yourself writing the same literal (`8`, `12`, `0.3`, `0.55`,
…) in 3+ places, add a token. The `V6.40` Design Polish pass alone
replaced **21 magic numbers** in 8 view files.

---

## Cross-cutting: undo / crash / logging

### Undo (`ImageGalleryUndoManager`)

Custom stack — **not** `Foundation.UndoManager`. The V6.14.4 audit found
that `Foundation.UndoManager.registerUndo(withTarget:)` deadlocks under
`@MainActor + ModelContainer + run loop` (Swift Testing + Xcode test
runner), causing BatchTests to time out at 60s.

```
@MainActor @Observable
final class ImageGalleryUndoManager {
    private struct Entry {
        let description: String
        let undo: () -> Void
        let redo: () -> Void
        let coalesceId: String?    // V6.35.3 — batch consecutive same-op
        let timestamp: Date
    }
    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []
    private let maxLevels = 50
    private let coalesceWindow: TimeInterval = 1.0
}
```

API:
- `registerAction(description, action, undo, coalesceId: nil)` — execute
  + register (Photos.app standard)
- `registerUndoOnly(description, undo, coalesceId: nil)` — already
  executed + register (for toast undo path)
- `undo()` / `redo()` / `clear()`

Coalesce (V6.35.3): a `coalesceId` of `"rotate"` means consecutive
rotations within 1s collapse to 1 undo entry. `⌘Z` then undoes the
whole batch. Photos.app behavior.

### Crash reporter (`CrashReporter`)

Local-only log writer. No telemetry, no Sentry, no Crashlytics.

Catches:
- `NSSetUncaughtExceptionHandler` (uncaught Obj-C / NSException)
- POSIX signals: `SIGSEGV`, `SIGABRT`, `SIGBUS`, `SIGFPE`, `SIGILL`

Implementation uses global `@_cdecl` functions because Swift closures
can't be passed to C function pointers:

```swift
@_cdecl("imageGalleryUncaughtExceptionHandler")
private func handleUncaughtException(_ exception: NSException) {
    crashType = "UncaughtException"
    // … write log
}
```

Log directory: `~/Library/Logs/ImageGallery/crash-<unix-timestamp>.log`.
User can reveal via Help menu "在 Finder 中显示崩溃日志".

### Logging (`Logger`)

Apple `os.Logger` with 5 subsystems:

| Subsystem | Use |
| --- | --- |
| `Logger.swiftData` | Persistence errors |
| `Logger.imageIO` | Thumbnail / rotation / markup |
| `Logger.recycleBin` | Recycle bin operations |
| `Logger.importer` | Import flow (V6.22.5, replaces 8 `print` calls) |
| `Logger.popoverDebug` | (legacy, retained for diagnostic) |

`bug-scan.py` flags any raw `print(` / `NSLog(` in production code as
HIGH. Use `Logger.<subsystem>.error(message, privacy: .public)` for
structured errors that show up in Console.app.

---

## Performance characteristics

### Targets

- **First photo to grid render**: < 500 ms (after import, no thumbnail yet)
- **Thumbnail warmup (50 photos)**: 1–2 s on M1, run in `.background`
  priority
- **Filter change to re-render**: < 50 ms for 1k-photo library
- **Marquee selection**: 60 fps (no main-thread IO during drag)
- **Immersive viewer open**: < 100 ms (image lazy-load in `Task`)

### Optimizations applied (V6.20+)

| Version | What | Why |
| --- | --- | --- |
| V6.20.0 | `libraryStats` cache | 7-8 O(n) → 2 O(n) per render |
| V6.22.0 | `ImageLoader.warmupThumbnails` startup batch (4 parallel) | First grid paint shows thumbnails immediately |
| V6.32.x | `Photo.rowHeight` deduped, `photosByID` dict instead of `first(where:)` | 200× speedup in `PhotoRowView` body |
| V6.35.2 | `ThumbnailCache` cost from `maxPixelSize²×4` to actual `cgImage.w*h*4` | 3-4× LRU efficiency |
| V6.35.3 | Undo coalesce | Single ⌘Z undoes batch ops |
| V6.38.0 | `visiblePhotos` / `selectedPhotosInVisible` / `resolvedSingle` caches | 5–10× speedup in ContentView body |
| V6.38.2 | `computeCellFrames` cached for marquee | Avoid O(n) frame recompute per drag tick |
| V6.58 | `ThumbnailCache` counters under `OSAllocatedUnfairLock` | Eliminate torn reads (TSan) |
| V6.59 | `libraryStats` key includes `photos.map(\.id)` hash | Fix stale sidebar counts |
| V6.95.0 | `ImageImporter.importURLs` async + `Task.detached(priority: .userInitiated)` SHA256 | 50 MB+ RAW imports no longer block main actor 100 ms–1 s |

### Profiled bottlenecks (still present, P3 future)

- `MarkupSheet` drawing redraws the whole canvas on every `mouseDragged`.
  Fix: incremental `setNeedsDisplay(_:)`.
- `MainSplitView` body is large; SwiftUI sometimes re-evaluates the
  sidebar even when only the grid changes. Fix: extract sub-views.

---

## Migration discipline

### SwiftData schema changes

1. **Never edit an existing schema in place** — production upgrades will
   crash on schema mismatch.
2. Add a new `enum ImageGallerySchemaVx: VersionedSchema` with the new
   field set.
3. Add a `.lightweight(fromVersion: …, toVersion: ImageGallerySchemaVx.self)`
   stage to `ImageGalleryMigrationPlan.stages`.
4. **Do not** add a custom (closure-based) stage — they crash production
   (V6.68 / V6.75 lessons).

### UserSettings key additions

1. Add a new `var foo: T = <default> { didSet { defaults.set(foo, forKey: "foo") } }`
   to `UserSettings.swift`.
2. Add the key string to the test cleanup list
   (`ContentViewModelStateTests.userSettingsKeys`).
3. Add a `reset()` line so "恢复全部为默认" works.

### Design token additions

1. Add to the appropriate enum in `DesignTokens.swift` with rationale
   comment.
2. Replace existing literals (if any) with the new token.
3. If the value differs by 1pt from an existing token, prefer a new
   **semantic** token (e.g. `Spacing.md` → `Spacing.cardPadding`).

---

## Architecture decision records

The project uses **both** ADR formats:

- **Inline file-header comments** (V<x.y>: entries) — for any decision whose
  rationale lives in the file itself. Most decisions are recorded this way.
  Each file's header has a list of `V<x.y>:` entries describing the decision
  history. Keeps the context next to the code.
- **`docs/adr/000N-name.md`** — for cross-cutting decisions that affect
  multiple files or whole project shape (build system, dependency policy,
  security model). See [`docs/adr/`](adr/) for the current set.

For major cross-cutting decisions, see:

| Decision | Where to read |
| --- | --- |
| Split `ContentViewModel` into 4 sub-models (V6.28) | `Models/ContentViewModel.swift` header |
| SwiftData V3 schema decision (V6.94.1) | `Models/ImageGallerySchema.swift` |
| SwiftUI `.toolbar` replacing NSToolbar (V6.74) | `Models/ContentViewModel.swift` and `ImageGalleryApp.swift` |
| Custom undo stack vs Foundation.UndoManager (V6.14.10) | `ImageGalleryUndoManager.swift` header |
| Crash reporter design (V6.64.2) | `Services/CrashReporter.swift` header |
| Markup serialization (V6.94.1) | `Models/MarkupService.swift` header |
| bug-scan static analysis (V6.22.4) | `bug-scan.py` header |
| V6.95.0 code-audit sweep (10 fixes) | `CHANGELOG.md` Unreleased / `bug-scan.py --check` |
| Release pipeline fully automated (V6.95.0) | [`docs/adr/0001-release-pipeline-fully-automated.md`](adr/0001-release-pipeline-fully-automated.md) |
| Zero third-party deps (project start) | [`docs/adr/0002-zero-third-party-dependencies.md`](adr/0002-zero-third-party-dependencies.md) |
| pbxproj `DEVELOPMENT_TEAM` placeholder + xcconfig override (V6.95.1) | [`docs/adr/0003-pbxproj-decentralized-config-via-xcconfig.md`](adr/0003-pbxproj-decentralized-config-via-xcconfig.md) |

When you make a non-trivial decision, add a `V<x.y>:` line to the
relevant file's header. The git log + changelog + file header give
the full rationale trail.

---

## Release pipeline (V6.95.0+)

The release pipeline is **fully automated** via GitHub Actions. Nothing
about signing, notarization, or DMG packaging is manual. This section
explains the moving parts; the actual workflow is at
`.github/workflows/release.yml`.

### Three gates, in order

```
1. ruby scripts/release-gate.rb     # project-config gate (cheap, no Xcode)
2. xcodebuild ... archive           # signed Release build
3. xcrun notarytool submit --wait   # Apple notarization (≈ 2–10 min)
   + xcrun stapler staple           # attach ticket to .dmg
4. softprops/action-gh-release      # upload to GitHub Release
```

Gate #1 is the new addition. The other three have always been the goal but
were previously TODO. Gate #1 is what makes the other three not surprise you
in CI — if the project configuration regresses, the gate fails before
`xcodebuild` even runs.

### App Sandbox

The app runs in App Sandbox. `ImageGallery/ImageGallery.entitlements` grants:

- `com.apple.security.app-sandbox` — the sandbox itself
- `com.apple.security.files.user-selected.read-write` — for the Open panel
  and drag-drop imports
- `com.apple.security.files.bookmarks.app-scope` — for the security-scoped
  bookmark system that lets the app re-open the same files across launches
  (the audit found bookmarks were a missing feature before V6.95.0; the
  entitlement is the prerequisite)

There is **no** `com.apple.security.assets.pictures.read-write` because the
Open panel is the only user-initiated import path — we don't enumerate
`~/Pictures` directly. If a future feature needs broader filesystem access,
add the entitlement first; don't try to escape the sandbox.

### Hardened Runtime

`ENABLE_HARDENED_RUNTIME = YES` in pbxproj. Required by
`xcrun notarytool submit` — submissions are refused without it. No
`com.apple.security.cs.*` exceptions are currently granted, which means
debugging a Release build requires re-signing locally with a debugger
entitlement.

### Code signing

`DEVELOPMENT_TEAM` is a placeholder (`""`) in pbxproj. The CI workflow
asserts the value is non-empty at archive time:

```bash
TEAM=$(plutil -extract DEVELOPMENT_TEAM raw -o - ImageGallery.xcodeproj/project.pbxproj)
if [ -z "$TEAM" ] || [ "$TEAM" = '""' ]; then
  echo "::error::DEVELOPMENT_TEAM is empty"
  exit 1
fi
```

Local developers fill in their team ID; CI reads it from a non-pushed
xcconfig override (or directly edits pbxproj on a release branch).

### Privacy manifest

`ImageGallery/PrivacyInfo.xcprivacy` declares three accessed-API categories
with the standard "user-facing" / "app-functionality" reasons:

- `FileTimestamp` (C617.1) — image EXIF read
- `UserDefaults` (CA92.1) — settings persistence
- `DiskSpace` (E174.1) — pre-import space check

`NSPrivacyTracking` is `false` and `NSPrivacyCollectedDataTypes` is empty.
The Xcode 16 file-system-synced project automatically bundles any file in
`ImageGallery/`, so no pbxproj edit is needed to add the manifest.

---

## See also

- [`docs/ROADMAP.md`](ROADMAP.md) — what's done, what's planned (v1.0.0 → v1.2.0+)
- [`docs/TROUBLESHOOTING.md`](TROUBLESHOOTING.md) — common build / runtime / CI issues and fixes
- [`docs/adr/`](adr/) — cross-cutting Architecture Decision Records
- [`docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md`](audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md) — the most recent full code audit (V1.0.0 baseline)
- [`CHANGELOG.md`](../CHANGELOG.md) — every V<x.y> change with rationale
- [`CONTRIBUTING.md`](../CONTRIBUTING.md) — how to contribute, PR checklist, release process
- [`TESTING.md`](../TESTING.md) — how to run / add tests
- [`SECURITY.md`](../SECURITY.md) — vulnerability reporting
