# Filter panel R1 — inspector language alignment (2026-12-03)

Scope: visual and interaction polish only. Filter semantics, grouping order, and
data model are unchanged.

## What changed

- Header: replaced the bordered “Done” button with the shared inspector close
  control (24 pt X, secondary, plain) and kept the active “Clear All” text
  action. The close control carries an accessibility label and identifier.
- Field rows: file type, document format, local file size, and color label now
  use the same 72 pt label + neutral borderless value menu as the photo info
  and batch inspectors. Menu labels no longer inherit the window tint.
- Hierarchy: the media category uses the shared secondary section header; field
  titles use the shared caption-style field label.
- Expandable project/tag content now fills the panel width and aligns checkboxes
  with shape and rating rows.
- The active-filter footer moved into the scroll view’s bottom safe area so it
  stays fully visible at 1400×860 and at the compact 1042×700 overlay width.
- Focus and Escape are attached to the shared drawer, covering both inline and
  compact presentations. X, Escape, and the existing state round-trip are
  covered by a UI test.
- Accessibility identifiers added for the close button, active chips, menu
  fields, project/tag/shape checkboxes, and rating buttons.

## Verification

- Build: `build-for-testing` succeeded.
- UI test: `FilterPanelUITest` passed (22.05 s) — open filter, apply rating,
  verify chip, clear, Escape close, reopen, X close.
- Unit suite: 1259 tests, 7 failures identical on clean HEAD 409d25a8
  (ContentViewModelInit, InkPalette ×2, PhotoNavigationOverlay,
  SettingsMigrationPolicy). No R1 regression.
- release-gate.rb: 11/11 PASS. Python unit tests: 119 PASS. Docs links PASS.
  `git diff --check` PASS.
- `run-static-analysis.py` remains red on HEAD because 73 keys from the
  advanced filter/search commit are missing all three localization values.
  This baseline issue predates R1 and is not introduced here.

## Evidence

| File | Size | State |
| --- | --- | --- |
| 01-filter-inline-1400-dark.jpg | 1400×860 pt (2×) | Inline drawer, unset filters, neutral value menus, X close |
| 02-filter-inline-active-footer-1400-dark.jpg | 1400×860 pt (2×) | Inline drawer with `横向` active; footer and smart-folder button fully visible |
| 03-filter-overlay-active-footer-1042-dark.jpg | 1042×700 pt (2×) | Compact overlay with active filter; footer fully visible above the window edge |

Verified in dark appearance on macOS 27.2.1 with the real library (47 items).
Light appearance evidence is scheduled after the light-mode pass.
