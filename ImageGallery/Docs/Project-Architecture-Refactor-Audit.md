# Project Architecture Refactor Audit

Date: 2026-07-11

This note tracks the current file-architecture refactor state and the next safe cleanup targets.

## Current top-level shape

- `App`: application entry, app delegate extensions, menu commands, notifications.
- `Core`: cache, logging, metadata, undo, constants, low-level utilities.
- `Domain`: SwiftData models and pure layout/search/statistics logic.
- `Features`: feature-specific views and controllers.
- `Presentation`: view models and shared presentation state.
- `Scenes`: window-level composition, including the main window and settings window.
- `Services`: app services such as storage, recycle bin, crash reporting, AppleScript.
- `UI`: reusable components, design tokens, copy, and UI-facing models.

## Recently cleaned empty legacy paths

These directories had no Swift files and were removed from the working tree:

- `ImageGallery/Features/Toolbar`
- `ImageGallery/Scenes/MainWindow/Toolbar`
- `ImageGallery/Scenes/MainWindow/Layout`

Because Git does not track empty directories, this cleanup should not affect source compilation.

## MainWindow status

`Scenes/MainWindow` is currently the most-refactored area.

- `PhotosStyle` is split by role:
  - `Shell`
  - `Toolbar`
  - `Sidebar`
  - `Grid`
  - `Support`
- `Root` is split by pipeline responsibility:
  - `Actions`
  - `Configuration`
  - `DataSync`
  - `Input`
  - `Lifecycle`
  - `Presentation`
  - `State`

Remaining watch item:

- `Root/Modifiers/ContentView+ContentBody+Modifiers.swift` is now thin, but the `Modifiers` directory only exists for this pipeline wrapper. Consider moving it to a future `Root/Pipeline` directory.

## Modules to keep for now

These paths are still actively used and should not be deleted as part of the architecture cleanup:

- `Scenes/MainWindow/PhotosStyle/Grid`
  - Owns the current Photos-style grid and thumbnail shell.
- `Features/Sidebar`
  - Currently owns `SmartFolderCreateSheet`, which is still presented from main-window sheets.
- `UI/Components/ViewMode*`
  - Still backs list/timeline view modes and settings/menu view-mode selection.

## Potential follow-up refactors

1. Reconcile old and new grid naming.
   - Keep `PhotosStyle/Grid` as the main Photos-style shell.
   - Done: cleared legacy `Features/LibraryGrid/Views`; reusable pieces were moved to clearer owners and unused remnants were deleted.
   - Done: moved the main-window-only list/timeline pane into `Scenes/MainWindow/PhotosStyle/Shell`.
   - Done: moved the list-view text highlighter into `UI/Components`.
   - Done: removed unused legacy detail panels after confirming no production references: `TrashDetailView`, `DuplicatesDetailView`, and `MultiSelectDetailView`.
   - Done: removed unused legacy detail helper views after confirming no production references: `InfoRow`, `DetailRatingPickerRow`, `FlowLayout`, `TagChip`, and `RatingStarsView`.
   - Done: moved the shared empty-state component into `UI/Components`.
   - Done: removed unused legacy `DateSectionHeader` after confirming the Photos-style main window no longer references it.
   - Done: removed unused legacy thumbnail effect helpers after confirming `CheckerboardBackground`, `Shimmer`, and `.shimmer()` have no production references.

2. Revisit `Features/Sidebar`.
   - `SmartFolderCreateSheet` may belong better under a smart-folder feature, settings-like sheet feature, or `Scenes/MainWindow/Root/Presentation/Sheets`.
   - Do not move until sheet ownership is decided.

3. Revisit `UI/Components/ViewMode*`.
   - These files are still shared by settings, app commands, and list/timeline presentation.
   - A future split could separate the enum/model from list/timeline views.

4. Clean historical comments.
   - Many files still contain versioned migration notes (`V6...`, old-path notes, "搬迁来源", compatibility logs).
   - Preserve comments that explain why behavior exists; remove comments that only document old refactor history.

5. Review largest files after structure cleanup.
   - `Presentation/ViewModels/Settings/Settings.swift`
   - `Features/PhotoViewer/Views/ZoomablePhotoView.swift`
   - `Features/PhotoViewer/Views/PhotoDetailView.swift`
   - `Presentation/ViewModels/Content/ContentViewModel.swift`
   - `Presentation/ViewModels/Grid/GridViewModel+Operations.swift`

## Recommended next step

Do a small ownership cleanup around `Root/Modifiers/ContentView+ContentBody+Modifiers.swift`:

- create `Scenes/MainWindow/Root/Pipeline`;
- move the pipeline wrapper there;
- rename the file to clarify that it is the main-window modifier pipeline, not a general modifier bucket.
