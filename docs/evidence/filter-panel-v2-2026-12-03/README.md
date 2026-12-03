# Filter inspector v2 — compact field rows (2026-12-03)

Scope: reshape the library filter inspector around the requested rows while
keeping the existing filter semantics. Product decision from the request:
shape filtering is removed; file type, file size, tags, color label, and rating
become the primary rows.

## What changed

- Shape filtering is removed end to end: the `PhotoShape` model, stats filter
  branches, smart-folder summary, grid cache key, toolbar/search chips, and the
  shape tests are gone. Legacy JSON or smart folders that still carry `shapes`
  decode it as an unknown key; that condition no longer participates in
  filtering. No data is rewritten or deleted.
- File type is an inline multi-select row: 图片 / 视频 / 音频 / 文档 / 网页 in
  one flow, each chip toggles independently (OR within the group). Document
  format appears as a secondary menu only when document is selected.
- File size keeps the existing size ranges in a neutral 72 pt label + value
  menu row.
- Tags are inline chips in a wrapping flow, sorted by localized name. Selecting
  more than one tag reveals the existing 任一标签 / 全部标签 segmented control
  without a wrapping field label.
- Color label is one row of swatches, including an outlined “no color” swatch.
  The empty swatch uses `secondaryLabelColor` so it stays visible in light and
  dark appearance.
- Rating is five stars plus an 未评分 action on the same row. The stars show the
  minimum rating; the unrated action is mutually exclusive with a minimum.
- Projects and import date moved into a collapsed 更多筛选 section. The active
  smart-folder footer remains pinned to the inspector's safe area.
- The old active-filter chip strip and shape section are removed; every active
  condition is now represented by the control that owns it.
- Added/updated accessibility identifiers on every row and its controls.

## Verification

- Build: `build-for-testing` succeeded; final app build succeeded.
- Unit suite: 1243 tests / 145 suites, 7 failures identical on clean HEAD
  115eb4ac (ContentViewModelInit thumbnailSize, InkPalette x2,
  PhotoNavigationOverlay, SettingsMigrationPolicy x2). Deleting the shape tests
  accounts for the lower total; no v2 regression.
- UI test: `FilterPanelUITest` passed twice (19.0 s and 19.4 s) after the final
  polish — open, apply rating, clear, Escape close, reopen, X close.
- `run-static-analysis.py`: PASS. The localization catalog now includes the
  filter inspector keys plus the 38 pre-existing advanced-search keys that were
  missing all three values on HEAD.
- `release-gate.rb`: 11/11 PASS. Python tests: pass. Docs links: pass.
  `git diff --check`: pass.
- Visual: dark and light at 1400×860 (inline drawer) and 1042×700 (compact
  overlay). At 1042×700 the smart-folder footer AX frame is y=708…728 inside a
  panel ending at y=740, so it is fully visible. Escape closes both routes.

## Evidence

The crops contain only the 320 pt inspector, not library photos.

| File | Size (pt) | State |
| --- | --- | --- |
| 01-filter-panel-dark-1400.jpg | 1400×860 | Dark, image + two tags + red label + 3 stars, footer visible |
| 02-filter-panel-dark-1042.jpg | 1042×700 | Dark compact overlay, same active state, footer visible |
| 03-filter-panel-light-1400.jpg | 1400×860 | Light, image + two tags + red label, empty color swatch visible |
| 04-filter-panel-light-1042.jpg | 1042×700 | Light compact overlay, same active state |
| 05-more-filters-dark-1400.jpg | 1400×860 | Dark, 更多筛选 expanded (project + import date) |
