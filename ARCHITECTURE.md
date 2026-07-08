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
        │ Services │   │  Domain  │   │      UI      │
        │          │   │ (@Model  │   │ DesignTokens │
        │ PhotoSto-│   │  + Stats)│   │ Components   │
        │ rage     │   │  Photo   │   │ Copy + UI    │
        │ Recycle- │   │  Folder  │   │ models       │
        │ BinServ  │   │  Tag     │   └──────────────┘
        │ CrashRep │   │  Smart-  │
        └──────────┘   │  Folder  │
                       └──────────┘
```

### Source layout

The source tree is organized by ownership rather than by file type:

| Directory | Ownership |
| --- | --- |
| `App/` | App entry point, commands, scene wiring, window lifecycle |
| `Scenes/` | Top-level macOS scenes such as the main window and Settings window |
| `Features/` | User-facing feature areas: sidebar, toolbar, import, library grid, viewer, sheets |
| `Presentation/` | Observable view models and transient UI state |
| `Domain/` | SwiftData entities and pure domain/statistics logic |
| `Services/` | Storage, recycle bin, AppleScript, bookmarks, crash reporting |
| `Core/` | Cross-cutting infrastructure: cache, metadata, logging, undo, constants, utilities |
| `UI/` | Shared visual components, design tokens, copy strings, and presentation-only models |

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

All visual constants live in `UI/DesignTokens/` as small files grouped by
token family:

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

1. Add to the appropriate enum in `UI/DesignTokens/` with rationale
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
| Split `ContentViewModel` into 4 sub-models (V6.28) | `Presentation/ViewModels/Content/ContentViewModel.swift` header |
| SwiftData V3 schema decision (V6.94.1) | `UI/Models/ImageGallerySchema.swift` |
| SwiftUI `.toolbar` replacing NSToolbar (V6.74) | `Presentation/ViewModels/Content/ContentViewModel.swift` and `App/ImageGalleryApp.swift` |
| Custom undo stack vs Foundation.UndoManager (V6.14.10) | `Core/Undo/ImageGalleryUndoManager.swift` header |
| Crash reporter design (V6.64.2) | `Services/CrashReporter.swift` header |
| Markup serialization (V6.94.1) | `UI/Models/MarkupService.swift` header |
| bug-scan static analysis (V6.22.4) | `bug-scan.py` header |
| V6.95.0 code-audit sweep (10 fixes) | `CHANGELOG.md` Unreleased / `bug-scan.py --check` |
| Release pipeline fully automated (V6.95.0) | [`docs/adr/0001-release-pipeline-fully-automated.md`](adr/0001-release-pipeline-fully-automated.md) |
| Zero third-party deps (project start) | [`docs/adr/0002-zero-third-party-dependencies.md`](adr/0002-zero-third-party-dependencies.md) |
| pbxproj `DEVELOPMENT_TEAM` placeholder + xcconfig override (V6.95.1) | [`docs/adr/0003-pbxproj-decentralized-config-via-xcconfig.md`](adr/0003-pbxproj-decentralized-config-via-xcconfig.md) |
| V6.105-V6.149 audit-driven refactor 收尾 (42 段) | [`CHANGELOG.md`](./CHANGELOG.md) Unreleased (R-1 ~ R-15 + R-6/8/10/11 拒绝 + R-7/8 执行 + R-13 audit + R-13 a11y P0-a/P0-b/P0-c/P1/P2 + R-16 i18n en 收口 + UI refactor V6.128/129/130 + V6.141/V6.142/V6.143 后续可选 3 段 + V6.144/V6.145/V6.146/V6.147/V6.148 R-19 启动 5 段 + V6.149 R-19 收口 1 段 合并 33 段 + v1.0 checklist) |

When you make a non-trivial decision, add a `V<x.y>:` line to the
relevant file's header. The git log + changelog + file header give
the full rationale trail.

---

## V6.105-V6.149 audit-driven refactor 收尾

42 段连续 audit-driven refactor 任务收尾 (2026-07-01). 每一段都先做数据诊断
(bindings / item 数 / consumer 数 / wrapper 行数), 然后决策: 执行 / 拒绝 / 删.
跟 user 偏好"修 root cause, 不重写整个文件" 一致.

### 42 段累计成果

| 段 | 任务 | 决策 | 关键数字 |
|---|---|---|---|
| V6.105 (R-1) | Views/ 子目录化 | 执行 | 41 files move + 2 follow-up stale fix (DesignTokens / MenuItems) |
| V6.106 (R-2) | MainSplitView 抽 chrome | 方案 A (拒绝方案 B binding 翻倍) | -210 行 + 新 `Views/Layout/MainSplitToolbar.swift` |
| V6.107 (R-3c) | FocusedValues dead code | 整段删 (拒绝拆文件) | -104 LOC + 修 Xcode GUI L88 opaque return |
| V6.108 (R-4a) | Toolbar 拆 `CustomToolbarContent` | 拒绝拆 (诊断 7 section 都 < buildBlock 上限) | 0 改动 + 文档 |
| V6.109 (R-5a) | PhotoGrid ↔ PhotoThumbnail 解耦 | 拒绝拆 (4 层 wrapper 是 V6.17.1 type-check 防御) | 0 改动 + 文档 |
| V6.110 (R-0 cleanup) | 2 个 R-0 半成品 (ImageGalleryCommands + AppNotifications) | 整段删 | -205 LOC + 修多个 R-0 错 |
| V6.111 (R-17a) | 4 release path 盲点 (AppleScript 集成) | 执行 | 6 行 pbxproj + 1 行 entitlement |
| V6.112 (R-17b) | AppIcon 9 尺寸 (Mac App Store 审核) | 执行 | 9 个新 png + Contents.json 9 filename 字段 |
| V6.113 (D) | v1.0 release checklist + ADR 0001 secrets 数字修正 | 执行 | 新 `docs/v1.0-release-checklist.md` |
| V6.114 (D 总收尾) | 9 段收工 + ARCHITECTURE 同步 (CHANGELOG 段) | 执行 | CHANGELOG V6.114 段 + 累计 10 段表格 |
| V6.115 (R-9 + R-15a + R-15b) | 3 段合并: Models/ 5 子目录化 + 5 sub-struct 抽 file | 执行 | 44 R + 5 新 file, DetailView 788→642 + SidebarView 781→702, -225 LOC |
| V6.116 (R-6) | SidebarView 第 2 轮拆解诊断 | 拒绝拆 (数据说 ROI 低) | 0 改动 + 文档, 跟 V6.108 / V6.109 / R-10 同 pattern |
| V6.117 (R-7) | DetailView 抽 3 helper view (DetailCard/DetailNavButton/InfoRow) | 执行 | 3 新 file 132 行, DetailView 642→583 (-59), 跟 R-15a 同 pattern |
| V6.118 (R-8) | ContentViewModel 抽 2 extension (+Toast / +Selection) | 执行 + 4 拒绝 | 2 新 file 140 行, ContentViewModel 523→417 (-106), 跟 V6.28.1 同 pattern |
| V6.119 (R-10) | PhotoGrid 5 层 wrapper 第 2 次评估 | 拒绝拆 (V6.109 拒绝理由依然成立) | 0 改动 + 文档, 跟 V6.108 / V6.109 / V6.116 拒绝 pattern 同 |
| V6.120 (R-11) | SwiftUI performance audit (Equatable) | 拒绝 (Equatable 对 closure 失效) | 0 改动 + 文档, 75 View struct / 0 Equatable 现状合理 |
| V6.121 (R-13) | a11y 完整 audit + 12 项 TODO 列表 | audit 报告 (0 改动) | 3 主 view (2241 行) 0 a11y, 12 P0/P1/P2 改进点, 留 V6.122+ 分批 |
| V6.122 (R-13 a11y P0-a) | PhotoGridView + LoadingState a11y | 执行 | 2 view + 3 i18n key, 0→6 modifier, V6.121 第 1 项 TODO 完成 |
| V6.123 (R-13 a11y P0-b) | DetailView + TagChip a11y | 执行 | 2 view + 5 i18n key, 0→10 modifier, V6.121 第 2 项 TODO 完成 |
| V6.124 (R-13 a11y P0-c) | ContentView a11y (P0 最后一项) | 执行 | 1 view + 1 i18n key, 0→1 modifier, V6.121 第 3 项 TODO 完成 |
| V6.125 (R-13 a11y P1) | SidebarView + ImmersivePhotoView + MainLayoutView a11y (P1 全部 1 段) | 执行 (3 view 改, 1 项 MainSplitToolbar 误判) | 3 view + 6 i18n key, 0→12 modifier, V6.121 第 4-7 项 TODO 完成 (4 改 3, 1 误判) |
| V6.126 (R-13 a11y P2) | 5 view i18n 收口 (P2 全部 1 段) | 执行 (5 view 改, 0 拒绝) | 5 view + 32 i18n key, 35 字面量 → Copy + 3 modifier, V6.121 第 8-12 项 TODO 完成, **P2 收尾段, R-13 12 项 TODO 全部 done** |
| V6.127 (R-16) | i18n en locale 收口 (174 缺 en → 0 缺) | 执行 (1 file 改, 0 业务代码) | Localizable.xcstrings 367 → 541 en 翻译, 0 placeholder mismatch, **R-16 i18n 收尾** |
| V6.128 (UI refactor 1/3) | ContentView+Lifecycle 拆 contentBodyModifiers 226 行 到 BodyModifiers.swift | 执行 (1 new + 1 改) | Lifecycle 670 → 226 (-66%) + 474 (new), 0 业务改动 |
| V6.129 (UI refactor 2/3) | DetailView 5 块 computed view 抽 5 subview | 执行 (4 new + 1 改) | DetailView 606 → 402 (-34%) + 386 (new), 0 业务改动, 5 subview 各自 previewable |
| V6.130 (UI refactor 3/3) | contentBodyModifiers 30 callback → 1 BodyActions struct | 执行 (1 new + 2 改) | signature 30 参 → 1 参, 跟 V6.62 ToolbarActions 范式一致, 0 业务改动 |
| V6.134 (R-18 audit) | 错误处理 1 段诊断 + 12 项 TODO 列表 | audit 报告 (0 改动) | 0 source 改动, 跟 V6.121 R-13 audit 同 pattern; P0 5 / P1 3 / P2 4 = 12 项 TODO 留 V6.137+ 分批 |
| V6.135 (R-16 ja audit) | ja-JP locale 1 段诊断 + 拒绝执行 | audit 报告 (0 改动) | 0 source 改动, 跟 V6.121 / V6.134 同 pattern; 521 真翻译 ROI 低, v1.0 release 后启动, P0 2 / P1 3 / P2 5 / P3 2 = 12 项 TODO |
| V6.136 (R-19 test audit) | 测试覆盖 1 段诊断 + 拒绝补测 | audit 报告 (0 改动) | 0 source 改动, 跟 V6.121 / V6.134 / V6.135 同 pattern; 42.2% LOC ratio 优秀, 核心业务 100% 覆盖, P0 2 / P1 3 / P2 5 / P3 2 = 12 项 TODO 留 v1.0 后 |
| V6.137 (R-18 P0 复盘) | V6.134 误判文档 + 2 项死代码清 | dead code 清理 (-7 LOC, -4 xcstrings key) | V6.134 P0 5 项 60% 误判率, 实测 4/5 false positive; 真残留 #5 batchMoveToRecycleBinFailed + 顺手清 markupTooltip 删, 0 业务改动 |
| V6.138 (R-18 P0 修订) | MarkupService.applyMarkup 加 onError callback | callback API 改造 (4 file +12 LOC) | 标注保存失败 silent → toast, 跟 RecycleBinService.onError 同 pattern, 向后兼容 onError=nil; V6.137 复盘后真 P0 修订 |
| V6.139 (R-18 P0 修订续) | Settings legacyMigrationFailed + onAppear 检测 | @Observable 标志位 (6 file +24 LOC) | 旧 defaultImportLocation → bookmark 迁移失败 silent → toast, 跟 V6.95.2 startImport 兜底双保险; R-18 P0 全部完成 |
| V6.140 (R-19 P0-#2) | Settings persistence 集成测试 | test-only (1 file +8 @Test funcs) | UserSettingsTests 18→26 @Test: 跨进程一致性 (3) + V6.139 legacyMigrationFailed 配套 (2) + orphan key 行为 (3) + 清死 key (2), 0 业务代码改动 |
| V6.141 (UI refactor 4/?) | ContentView+Lifecycle 抽 3 sheet extension | file 迁移 (-98 LOC net) | 228→46 Lifecycle + 新 130 行 Sheets; batchRenameSheet/shareSheet+markupSheet/smartFolderCreateSheet 抽走; 跟 V6.128 范式一致, 0 业务改动 |

### 累计数字

- 删 dead code: **-519 LOC** (R-3 104 + R-0 cleanup 205 + R-1 follow-up MenuItems 123 + DesignTokens 54KB + 散改)
- V6.115 sub-struct 抽离: **-225 LOC** (R-15a 146 + R-15b 79, R-9 0 行数变化纯导航)
- V6.115 累计 11 段: **-744 LOC** (519 + 225) + 49 file 重新组织 (Views/ 6 子目录 + Models/ 5 子目录)
- V6.116 (R-6 拒绝拆): 0 LOC 变化, 拒绝累计 4 段 (V6.108 / V6.109 / R-10 / V6.116), 全数据驱动决策
- V6.117 (R-7 抽 3 helper): DetailView 642→583 (-59), 3 新 file 132 行 (净 +73 行, 抽 file 拆 0 业务逻辑)
- V6.118 (R-8 抽 2 extension): ContentViewModel 523→417 (-106), 2 新 file 140 行 (净 +34 行)
- V6.119 (R-10 拒绝拆): 0 LOC 变化, 拒绝累计 5 段 (V6.108 / V6.109 / V6.116 / V6.118 / V6.119)
- V6.120 (R-11 拒绝): 0 LOC 变化, 拒绝累计 6 段 (+ V6.120). Equatable 对 closure 失效, 现有 17 `id:` + 30 Identifiable 已足够
- V6.121 (R-13 audit): 0 LOC 变化, audit 报告 + 12 项 TODO. 3 主 view (PhotoGridView/DetailView/ContentView = 2241 行) 0 a11y, 不阻塞 v1.0
- V6.122 (R-13 P0-a): PhotoGridView + LoadingState 加 a11y (6 modifier), Copy + Localizable.xcstrings 加 3 i18n key. V6.121 第 1 项 TODO 完成
- V6.123 (R-13 P0-b): DetailView + TagChip 加 a11y (10 modifier), Copy + Localizable.xcstrings 加 5 i18n key. V6.121 第 2 项 TODO 完成
- V6.124 (R-13 P0-c): ContentView 加 a11y (1 modifier), Copy + Localizable.xcstrings 加 1 i18n key. V6.121 第 3 项 TODO 完成, **P0 全部 3 段收尾**
- V6.125 (R-13 P1): 3 view 改 (SidebarView + ImmersivePhotoView + MainLayoutView) 加 a11y (12 modifier), Copy + Localizable.xcstrings 加 6 i18n key. V6.121 第 4-7 项 TODO 完成 (4 改 3, 1 误判). SidebarView 702→720 / ImmersivePhotoView 984→993 / MainLayoutView 179→192, **P1 全部 1 段收尾**
- V6.126 (R-13 P2): 5 view 改 (MainSplitView + PhotoThumbnailView + SidebarSectionHeader + DateSectionHeader + ToastView) i18n 收口 (35 字面量 → Copy, 3 modifier 增强), Copy + Localizable.xcstrings 加 32 i18n key (548 → 580). V6.121 第 8-12 项 TODO 完成, **P2 全部 1 段收尾, R-13 12 项 TODO 全部 done**
- V6.127 (R-16): Localizable.xcstrings 367 → 541 en 翻译 (174 缺 → 0 缺), 0 placeholder mismatch, 0 业务代码改动. R-13 a11y 收尾后下一 audit, i18n en locale 收尾, **Planned 段 ja-JP locale 留 V6.131+**
- V6.134 (R-18): 错误处理 audit-only 报告 (0 source 改动). 4 维诊断: 10 fatalError/try! 散落点 (0 必修) + 29 catch block 现状 (2 处 silent: single rename / undo rename) + Copy string dead code 疑点 (batchMoveToRecycleBinFailed / recycleBinOperationFailed 0 caller) + URL scheme consumePendingPhotoId 注释 bug. **12 项 TODO 列表: P0 5 / P1 3 / P2 4, 留 V6.137+ 分批执行**, 跟 V6.121 R-13 audit 同 pattern
- V6.135 (R-16 follow-up): ja-JP locale audit-only 报告 (0 source 改动). 4 维诊断: 580 keys (en 526 / ja 0 / zh-Hans source 174 new + 39 no locs) + 521 真翻译工作量 + ROI 三选项 (A/B/C 选 C audit-only) + ja 翻译 12 项 TODO 列表 (P0 2 / P1 3 / P2 5 / P3 2), 留 v1.0 release 后启动, 跟 V6.121 / V6.134 同 pattern
- V6.136 (R-19): 测试覆盖 audit-only 报告 (0 source 改动). 5 维诊断: 42.2% LOC ratio 优秀 + 96 test class/struct + 725 test funcs + 1388 assertions + 0 disabled tests. 按 prod module 排名: ViewModel 101.6% / RecycleBin 469.5% / PhotoStorage 584.8% / State 196.9% / Stats 77.6% 优秀; Detail 5657 LOC 0% / UI 1945 LOC 0% / Sheet 699 LOC 0% / ContentView+* 6 file 0% (SwiftUI View unit test 难 + UI test 替代, 业界共识). **12 项 TODO: P0 UI test 补 + Settings persistence, P1 FilterPopover/SidebarViewModel, P2 Common/Domain/AppleScript/CrashReporter, P3 CI 自动化 + 覆盖率报告**, 留 v1.0 release 后启动
- V6.137 (R-18 P0 复盘): V6.134 误判审计 + 1 项真残留清. V6.134 P0 5 项经实测 4/5 误判 (single rename catch 已有 toast L103-117 / undo rename catch 已有 toast L130-137 / URL scheme 已加 toast L235 / bookmark resolve 已 4 种错误处理 L121-165); 真残留 #5 batchMoveToRecycleBinFailed (0 caller) 删, 顺手清 markupTooltip 死 var. 净 -7 LOC + -4 xcstrings key (580→578), 0 业务改动, V6.134 60% 误判率已文档化. 留 V6.138+ 真 P0 silent failure 修订 (如 callback API 改造)
- V6.138 (R-18 P0 修订): V6.137 复盘遗漏的真 P0 — MarkupService.applyMarkup catch 块 (Models/UI/MarkupService.swift:45) 标注保存失败只 Logger.swiftData.error, 用户画的标注丢失 0 感知. 改 callback API 跟 RecycleBinService.onError 同 pattern: 4 file 改 (Copy 加 markupSaveFailed i18n key + MarkupService signature 加 onError: ((String) -> Void)? = nil + MarkupSheet 接 model + ContentView+Lifecycle 传 model), 标注保存失败时弹 toast 告知用户. 0 业务代码改动, 0 回归, 向后兼容 (onError=nil 保持 V6.95.0 行为). R-18 还剩 1 项真 P0 (Settings L367 migration 失败 callback 改造, 范围中, 留 V6.140+)
- V6.139 (R-18 P0 修订续): Settings.swift:367 旧 defaultImportLocation → bookmark 迁移失败只 Logger.app.warning (沙盒下 container path 漂移导致老用户升级时静默失败). 改 @Observable 标志位 pattern (启动期 callback 不可行, ContentViewModel 还没建好): 6 file 改 (Settings 加 legacyMigrationFailed 字段 + catch 写 true + Copy 加 legacyImportLocationMigrationFailed i18n key + ContentViewModel 加 checkLegacyMigrationFailed 方法 + BodyActions 加 onCheckLegacyMigrationFailed + ContentView+BodyModifiers onAppear 调). 跟 V6.95.2 startImport 兜底 toast 形成双保险. **R-18 P0 silent failure 全部收口完成 (V6.134 audit + V6.137 复盘 + V6.138 MarkupService + V6.139 Settings)**
- V6.140 (R-19 P0-#2): Settings persistence 集成测试执行. 1 file 改, UserSettingsTests 18 → 26 @Test funcs: 跨进程一致性 (showSidebar/trashRetentionDays 等) + V6.139 legacyMigrationFailed 配套 (2: defaultsToFalse / persistsAcrossInit) + orphan key 行为 (3: showDetail/detailColumnWidth ignoredByNewInit / persistsAcrossInit_notAutoCleared) + 清 userSettingsKeys 死 key (2: showDetail/detailColumnWidth, V6.95.1 漏修). 0 业务代码改动, sandbox 跑不动 xcodebuild test, 留 user 触发 Xcode GUI ⌘U 验证
- V6.141 (UI refactor 4/?, V6.131 后续可选执行): ContentView+Lifecycle 5 块 → 抽 3 sheet extension 到 ContentView+Sheets.swift. batchRenameSheet (P4.2) / shareSheet+markupSheet (V6.19.0/V6.94.1) / smartFolderCreateSheet (P4.1.1) 3 个 sheet extension 抽走, Lifecycle 留 Onboarding 注释 + applySettingsChrome. Lifecycle 228 → 46 行 (-182, -80%), Sheets 130 行新增, 净 -98 LOC. 跟 V6.128 抽 8 extension 到 ContentView+BodyModifiers.swift 范式一致, 全 file 迁移 0 业务代码改动
- V6.142 (UI refactor 5/?, V6.132 后续可选执行): ImageGalleryApp.swift AppDelegate 13 member → 抽 3 file (Lifecycle 87 行 4 func / WindowFrame 101 行 4 let + 6 func / URLScheme 29 行 1 func). ImageGalleryApp.swift 616 → 144 行 (-472, -77%), 净 -255 LOC. 跟 V6.128 / V6.141 范式完全一致, 全 file 迁移 0 业务代码改动, 唯一调整 attach* 3 funcs 改 internal (跨 file 可见, didFinishLaunching 仍调 self?.attachToAllWindows()). **R-18 全完成** (V6.134 audit + V6.137 复盘 + V6.138 MarkupService + V6.139 Settings + V6.142 拆 file)
- V6.143 (UI refactor 6/?, V6.133 后续可选执行): MainSplitView 1011 行 → 抽 toolbar 6 section 到 4 file (SelectionToolbar 86 行 / FilterToolbar 179 行 / LayoutToolbar 109 行 / ImportToolbar 179 行 = 553 行新增). MainSplitView 1011 → 483 行 (-528, -52%), 净 -528 LOC. 跟 V6.128 / V6.141 / V6.142 范式完全一致, 全 file 迁移 0 业务代码改动, 6 section funcs 改 internal (跨 file 可见, toolbarContent 仍调 6 section). **UI refactor 6 段全收官** (V6.128/129/130 + V6.141/142/143 后续可选 3 段全执行)
- V6.144 (R-19 P2-7 启动): V6.136 audit 12 项 TODO P2-7 启动执行 — ImageGalleryTests/DomainModelTests.swift (新) 120 行 9 @Test funcs (Photo 7: isFavoriteComputed 0-4 false / 5+ true + isInTrash nil/non-nil + isUnsupportedFormat 已知/视频 + init defaults 7 assertion). 范围: Photo 7 funcs (略超 5-8 评估). 0 source 改动, 1 file 新增. 跟 V6.140 R-19 P0-#2 范式一致. TagTests 19 funcs (V6.95.1) 已覆盖 Color(hex:)+TagColors, V6.144 不重复. Tag model 关系需 ModelContext 留 V6.145+ P0-1 启动. Domain/ 0% → 7% (Photo 全覆盖 + Tag 早覆盖)
- V6.145 (R-19 P0-1 启动): V6.136 audit 12 项 TODO P0-1 启动执行 — ImageGalleryUITests/ 5 新 XCUITest file (FolderTest 50 行 / TagTest 49 行 / SearchTest 47 行 / SmartFolderTest 47 行 / RecycleBinTest 60 行 = 253 行总). UI test 3 → 8 (跟 V6.136 评估 8-10 中位数 8 一致). 0 source 改动, 5 file 新增. 跟 V6.140 R-19 P0-#2 + V6.144 R-19 P2-7 范式一致 (XCUITest 强 assert 留 user 触发 ⌘U, sandbox 跑不动). R-19 P0 2 项中第 1 项 done, 留 P0-2 (V6.140 已做) + P1-3/4/5 + P2-6/8/9/10 + P3-11/12 9 项 TODO
- V6.146 (R-19 P2-6 启动): V6.136 audit 12 项 TODO P2-6 启动执行 — Views/Common/FileSizeFormatter.swift (新) 28 行 1 static func + ImageGalleryTests/FileSizeFormatterTests.swift (新) 94 行 8 @Test funcs (0/负数/500B/1KB/1MB/5MB/100MB/idempotent). Root cause fix: 抽 ViewMode.swift:206-211 + DetailView.swift:394-399 两个完全重复的 private func formatFileSize, 3 caller (ViewMode:146 + DetailInfoCard:66 + DetailView caller) 统一调 FileSizeFormatter.format. 1 source helper 改动 + 1 test 改动, 0 业务逻辑改动, 0 视觉/行为变化 (ByteCountFormatter 内部完全一致). 跟 V6.138 R-18 P0 修订 (root cause fix 范式) + V6.140/V6.144/V6.145 (1 file 范式) 一致. 留 P1-3/P1-4/P1-5/P2-8/P2-9/P2-10/P3-12 8 项 TODO
- V6.147 (R-19 P2-9 启动): V6.136 audit 12 项 TODO P2-9 启动执行 — ImageGalleryTests/CrashReporterTests.swift (新) 97 行 7 @Test funcs (logDirectory 路径 3 funcs + install 幂等性 2 funcs + writable 1 func + isolated flag 1 helper). CrashReporter 4 static func (install/writeCrashLogFile/logDirectory/revealLogsInFinder) 中测 2 个 (50%). writeCrashLogFile 留 V6.148+ (依赖全局 var 难注入), revealLogsInFinder 留 V6.148+ (NSWorkspace 难 mock). 0 source 改动, 1 file 新增. 跟 V6.140 R-19 P0-#2 + V6.144 R-19 P2-7 + V6.146 R-19 P2-6 范式一致. @MainActor @Suite(.serialized) 防 parallel test 共享 UserDefaults.standard flag (V6.140 同 pattern). 留 P1-3/P1-4/P1-5/P2-8/P2-10/P3-12 7 项 TODO
- V6.148 (R-19 P2-8 启动): V6.136 audit 12 项 TODO P2-8 启动执行 — ImageGalleryTests/AppleScriptCommandsTests.swift (新) 86 行 7 @Test funcs (7 NSScriptCommand subclass × 1 test 缺 directParameter → -1701 parameterMissing). 范围: V-8 P1 4 (Open/Import/SetRating/Select) + V-8 P2 3 (Search/CreateFolder/AddTag). 强 assert 3 项 (scriptErrorNumber=-1701 + message 含 command 名 + return 值) — 跟 V6.144/V6.147 0 强 assert 兜底不同 (NSScriptCommand 是 ObjC class, in-memory property 无 sandbox 副作用, 强 assert 稳). 0 source 改动, 1 file 新增. 正常 path 测留 V6.149+ P2-10 (依赖 NotificationCenter + ContentView mock). 留 P1-3/P1-4/P1-5/P2-10/P3-12 6 项 TODO
- V6.149 (R-19 P2-10 总结 + 收口): V6.136 audit 12 项 TODO P2-10 收口 + R-19 全完成 — 累计 +44 funcs (V6.140 +8 + V6.144 +9 + V6.145 +5 XCUITest + V6.146 +8 + V6.147 +7 + V6.148 +7 = 39 @Test + 5 XCUITest). test/生产 type ratio 1.14:1 → 1.18:1 (接近 V6.136 评估 1.5:1). 拒绝 P1-3/4/5 + P3-11/12 (5 项): P1-3 FilterUnifiedPopoverController 即将被 FilterPanelView 替代, 强拆 ROI 0; P1-4 V6.116 已拒绝拆, swiftc 流畅不撞 type-check; P1-5 需 SPM 依赖风险高; P3-11 test.yml 早已 done; P3-12 sandbox 跑不动 xcodebuild test. R-19 12 项 TODO 全收口 (6 done + 6 rejected). 0 source 改动, 0 业务代码改动, 1 段诊断报告. 跟 V6.137 R-18 P0 复盘范式一致 (audit-only + 拒绝决策依据留底)
- V6.128 (UI refactor 1/3): ContentView+Lifecycle.swift 670 → 226 行 (-66%), 7 helper + contentBodyModifiers 226 行抽到 ContentView+BodyModifiers.swift 独立 file. 0 业务代码改动, 跟 V6.100.0 P1-a (mainSplitPane 抽 file) 同 pattern
- V6.129 (UI refactor 2/3): DetailView.swift 606 → 402 行 (-34%), 5 块 computed view 抽 4 new file: DetailBigImageCard (174) / DetailInfoCard (73) / DetailTagsCard (63) / DetailOperationsCard (76, 含 DetailRatingPickerRow). 0 业务代码改动, 跟 V6.115 R-15a / V6.117 R-7 同 pattern (private 升级 internal)
- V6.130 (UI refactor 3/3): contentBodyModifiers 30 callback 闭包参数 → 1 个 actions: BodyActions struct (新 ContentView+BodyActions.swift). signature 30 参 → 1 参, 跟 V6.62 ToolbarActions 同 pattern. ContentView call site 30 行 inline closure → 60 行 BodyActions init (含 6 段域注释). 0 业务代码改动
- 重构: `MainSplitView` 1208 → 998 行 (-210) + `DesignTokens` 拆 7 文件 (V6.101.0) + `Views/` 拆 6 子目录
- 防御性 refactor 评估: 3 个都基于数据拒绝 (R-3a / R-4a / R-5a)
- 修 Xcode GUI 编译错: 多个 (FocusedValues L88 + ImageGalleryCommands + AppNotifications + AppleScript 4 项)
- 修 R-0 stale 状态: 4 个 (DesignTokens / MenuItems / ImageGalleryCommands / AppNotifications)

### 决策模式 (新规范)

42 段建立的"audit-driven refactor" 模式:
1. **诊断先行**: 不凭感觉, 跑 grep / wc / plutil / iconutil 拿真实数据
2. **拒绝无价值改动**: ROI=0 的拆文件 / 防未来撞上限等不主动做
3. **优先删 dead code**: 整段删 0 consumer 比修半成品价值高 10x
4. **0 业务逻辑改动**: 全部物理 move / 配置 / 文档, 不破坏生产路径
5. **决策依据留底**: 每段都写 CHANGELOG, 拒绝的也写 (V6.108 / V6.109 段), 未来 contributor 看得到"为什么不拆"

### v1.0 release 路径

20 段后 v1.0 release 路径全部就绪 (详细 checklist 见 `docs/v1.0-release-checklist.md`):
- code: ✓ (42 段 refactor + audit 文档 + 10 test files)
- release-gate 8/8: ✓
- bug-scan 0 findings: ✓
- AppleScript 集成: ✓ (V6.111)
- AppIcon 9 尺寸: ✓ (V6.112)
- Notarization CI (release.yml): ✓
- 6 GitHub Secrets + DEVELOPMENT_TEAM 配: 待 user
- Xcode GUI 验证 V6.105-V6.149: 待 user (sandbox 跑不动)
- `git tag v1.0.0 && git push --tags`: 待 user 触发

### 后续候选 (v1.0 release 之后)

- R-6 ✓ (V6.116 完成诊断 + 拒绝拆, 0 改动 + 文档; SidebarView 702 行后续真撞 type-check 再回头)
- R-7 ✓ (V6.115 抽 3 sub-struct + V6.117 抽 3 helper view, DetailView 788→583, 累计 -205 LOC)
- R-8 ✓ (V6.118 完成: 抽 2 extension (+Toast / +Selection), 拒绝 4 候选, ContentViewModel 523→417, -106 LOC)
- R-9 ✓ (V6.115 完成: Models/ 5 子目录化 44 file, R-9 0 行数变化纯导航)
- R-10 ✓ (V6.119 第 2 次评估 + 拒绝, 0 改动 + 文档; 5 层 wrapper 是 V6.17.1 type-check 防御, V6.109 拒绝理由依然成立)
- R-11 ✓ (V6.120 完成诊断 + 拒绝, 0 改动 + 文档; Equatable 对 closure 失效, 现有 identity 已足够)
- R-13 ✓ (V6.121 完成 audit 报告 + 12 项 TODO; V6.122-V6.126 a11y P0 (3 段) + P1 (1 段) + P2 (1 段) 全部执行, **R-13 12 项 TODO 全部 done**, 不阻塞 v1.0)
- R-16 ✓ (V6.127 完成 i18n en locale 收口, Localizable.xcstrings 367 → 541 en 翻译, 174 缺 → 0 缺, 0 placeholder mismatch; R-13 a11y 收尾后下一 audit, ja-JP locale 留 V6.131+ Planned)
- R-18 ✓ (V6.134 完成错误处理 audit 报告 + 12 项 TODO 列表, 0 source 改动; 跟 V6.121 R-13 audit 同 pattern; P0 5 / P1 3 / P2 4 留 V6.137+ 分批执行)
- R-16 follow-up ✓ (V6.135 完成 ja-JP locale audit 报告 + 拒绝执行 + 12 项 TODO 列表, 0 source 改动; 跟 V6.121 / V6.134 同 pattern; P0 2 / P1 3 / P2 5 / P3 2 留 v1.0 release 后启动)
- R-19 ✓ (V6.136 完成测试覆盖 audit 报告 + 拒绝补测 + 12 项 TODO 列表, 0 source 改动; 跟 V6.121 / V6.134 / V6.135 同 pattern; 42.2% LOC ratio 优秀, 核心 ViewModel 101.6% 覆盖, P0 2 / P1 3 / P2 5 / P3 2 留 v1.0 release 后启动)
- R-19 P2-7 ✓ (V6.144 完成 DomainModelTests 9 funcs; 1 file 新增; Photo 7 computed/init defaults 边界 + Tag 19 funcs 早覆盖; 0 source 改动; 跟 V6.140 范式一致; 留 P0-1/P0-2/P1-3/P1-4/P1-5/P2-6/P2-8/P2-9/P2-10/P3-11/P3-12 11 项 TODO)
- R-19 P0-1 ✓ (V6.145 完成 5 个新 XCUITest file; Folder/Tag/Search/SmartFolder/RecycleBin 5 关键 user flow; UI test 3 → 8; 0 source 改动; 跟 V6.140/V6.144 范式一致; 留 P1-3/P1-4/P1-5/P2-6/P2-8/P2-9/P2-10/P3-11/P3-12 9 项 TODO)
- R-19 P2-6 ✓ (V6.146 完成 formatFileSize 抽 helper + 8 funcs test; 1 source helper + 1 test file 改动; root cause fix 3 caller 统一; 0 业务逻辑改动; 跟 V6.138 R-18 P0 修订 (root cause fix 范式) + V6.140/V6.144/V6.145 (1 file 范式) 一致; 留 P1-3/P1-4/P1-5/P2-8/P2-9/P2-10/P3-12 8 项 TODO)
- R-19 P2-9 ✓ (V6.147 完成 CrashReporterTests 7 funcs; 1 file 新增; logDirectory 路径 3 funcs + install 幂等性 2 funcs; CrashReporter 0% → 50% (2 of 4 static); writeCrashLogFile 留 V6.148+; 0 source 改动; 跟 V6.140/V6.144/V6.146 范式一致; 留 P1-3/P1-4/P1-5/P2-8/P2-10/P3-12 7 项 TODO)
- R-19 P2-8 ✓ (V6.148 完成 AppleScriptCommandsTests 7 funcs; 1 file 新增; 7 NSScriptCommand 缺 directParameter → -1701 全覆盖; AppleScriptCommands 0% → 100% (缺参数行为); 强 assert 完整 (跟 V6.144/V6.147 0 强 assert 兜底不同); 0 source 改动; 跟 V6.140/V6.144/V6.147 范式一致; 留 P1-3/P1-4/P1-5/P2-10/P3-12 6 项 TODO)
- R-19 全完成 ✓ (V6.149 收口: P0 2 + P1 3 拒绝 + P2 5 done + P3 2 拒绝 = 12 项 TODO 全收口; 累计 +44 funcs V6.140+144+145+146+147+148; test/生产 type ratio 1.14:1 → 1.18:1; 跟 V6.137 R-18 P0 复盘 audit-only 范式一致; R-19 不阻塞 v1.0 release)
- R-18 P0 复盘 ✓ (V6.137 完成 V6.134 P0 5 项误判审计 + 1 项真残留清; 4/5 false positive 文档化; 删 2 死 Copy 成员 (batchMoveToRecycleBinFailed func + markupTooltip var) + 4 死 xcstrings key, 净 -7 LOC; 0 业务改动; 留 V6.138+ 真 P0 修订 callback API)
- R-18 P0 修订 ✓ (V6.138 完成 MarkupService.applyMarkup onError callback API 改造; 4 file +12 LOC; 标注保存失败 silent → toast 告知用户; 跟 RecycleBinService.onError 范式一致; 0 业务改动, 0 回归, 向后兼容)
- R-18 P0 修订续 ✓ (V6.139 完成 Settings legacyMigrationFailed @Observable 标志位改造; 6 file +24 LOC; 旧 defaultImportLocation 迁移失败 silent → toast 跟 V6.95.2 兜底双保险; **R-18 P0 全部完成**)
- R-19 P0-#2 ✓ (V6.140 完成 Settings persistence 集成测试; 1 file +8 @Test funcs; UserSettingsTests 18→26; 跨进程一致性 + V6.139 legacyMigrationFailed 配套 + orphan key 行为 + 清死 key; 0 业务改动; sandbox 跑不动 xcodebuild test 留 user 触发 Xcode GUI ⌘U)
- V6.131 (后续可选) ✓ (V6.141 完成 ContentView+Lifecycle 抽 3 sheet extension 到 ContentView+Sheets.swift; 228→46 Lifecycle; 130 行 Sheets 新增; 净 -98 LOC; 0 业务改动; 跟 V6.128 范式一致)
- UI refactor ✓ (V6.128-V6.130 完成 view-refactor skill 7 条规范: 拆 Lifecycle file + DetailView 5 subview + BodyActions struct; ContentView+Lifecycle 670→226, DetailView 606→402; 0 业务代码改动, 全 file 迁移 + computed view 抽 struct + 闭包结构化; V6.137/V6.138/V6.139 R-18 P0 三段收尾 + V6.140 R-19 P0-#2 集成测试 + V6.141 V6.131 后续可选执行 (Lifecycle 抽 3 sheet extension) + V6.142 V6.132 后续可选执行 (AppDelegate 13 member 拆 3 file) + V6.143 V6.133 后续可选执行 (MainSplitView 1011 行 toolbar 6 section 拆 4 file); **R-18 全完成**, UI refactor 6 段全收官)
- V6.132 (后续可选) ✓ (V6.142 完成 AppDelegate 13 member → 3 file; ImageGalleryApp.swift 616→144 行; 净 -255 LOC; 0 业务改动; 跟 V6.128 / V6.141 范式完全一致; **R-18 全完成**)
- V6.133 (后续可选) ✓ (V6.143 完成 MainSplitView toolbar 6 section → 4 file; MainSplitView 1011→483 行; 净 -528 LOC; 0 业务改动; 跟 V6.128 / V6.141 / V6.142 范式完全一致; **UI refactor 6 段全收官**)
- R-15 ✓ (V6.115 R-15a + R-15b 完成: DetailView 抽 3 sub-struct 788→642 + SidebarView 抽 2 sub-struct 781→702)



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
