# ImageGallery

> A macOS-native photo manager with folders, tags, ratings, smart folders,
> recycle bin, batch operations, PencilKit-style markup and a polished Photos.app-inspired UI.

[![Platform: macOS 15.5+](https://img.shields.io/badge/macOS-15.5%2B-blue)](https://developer.apple.com/macos)
[![Swift 5.0](https://img.shields.io/badge/Swift-5.0-orange)](https://swift.org)
[![SwiftData + SwiftUI](https://img.shields.io/badge/SwiftData%20%2B%20SwiftUI-green)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow)](./LICENSE)
[![CI: build + test + XCUITest + bug-scan](https://img.shields.io/badge/CI-passing-brightgreen)](./.github/workflows/test.yml)

ImageGallery is a personal photo library app for macOS. It copies imported photos
into app-owned storage under `~/Library/Application Support/ImageGallery/Photos/`,
indexes them with **SwiftData** (3 schemas: `Photo`, `Folder`, `Tag` + `SmartFolder`),
and presents them through a `NavigationSplitView` with masonry/grid/list/timeline
modes — a strict subset of the macOS **Photos.app** UX, rebuilt from scratch in
pure SwiftUI + AppKit.

> 📌 Project status: pre-release (v1.0, build 1). 600+ commits, 1800+ unit tests,
> 4 XCUITest smoke flows, SwiftData V1→V2→V3 lightweight migration verified.

---

## ✨ Features

### Library
- 📁 **Folders** — drag photos into folders, multi-select move
- 🏷 **Tags** — multi-tag with chips, color palette
- ⭐ **Ratings** — 0–5 stars, ⌘0–⌘5 keyboard; `rating >= 5` is "favorites"
- 🗂 **Smart folders** — saved filter combinations (Photos.app Smart Album style)
- 🗑 **Recycle bin** — soft delete with 7/30/90 day retention, auto-purge on launch

### Browse
- 🖼 **3 view modes** — Grid (masonry/square), List, Timeline
- 📐 **Adaptive thumbnail size** — slider 100–400 pt, ⌘+ / ⌘-
- 🔍 **Live search** — filename/folder/tag/note + recent searches (⌘F)
- 🎯 **Marquee selection** — drag to box-select (Photos.app standard)
- 📅 **Date grouping** — Today / Yesterday / This Week / Month / Year (⌘R resets filters)

### Organize
- ✏️ **Batch rename** — `{n}` / `{n:N}` / `{originalName}` template (⌘⇧R)
- ⭐ **Batch rate / tag / move** — multi-select toolbar
- 🔁 **Undo / Redo** — custom stack (avoids `Foundation.UndoManager` run-loop deadlock)
- 📋 **Copy to clipboard** — multi-format `NSPasteboardItem` (Finder + Photoshop compatible)
- 📤 **Export** — NSOpenPanel directory picker, collision-safe

### View
- 🖍 **Markup (PencilKit-style)** — pen / marker / eraser + colors, plist serialized
- 🖼 **Immersive viewer** — full-screen ⌘↩, ‹ / ›, ⌘[ / ⌘]
- 🔄 **Rotate** — EXIF rewrite, thumbnail cache invalidation, ⌘← / ⌘→
- 🗣 **Speak** — `AVSpeechSynthesizer`, ⌘S (Edit > Speech)

### System
- 🌗 **Appearance** — Light / Dark / System
- 🌍 **Localization** — zh-Hans / zh-Hant / en (`.xcstrings`)
- ♿ **Accessibility** — VoiceOver labels, focus rings, dynamic type
- 💥 **Crash reporter** — local-only log writer, no telemetry

### Architecture
- 🚀 **SwiftData V1→V2→V3** with `VersionedSchema` + auto-reset on corruption
- 🧠 **MVVM** — `@Observable` sub-models (`GridViewModel`, `ImportViewModel`, `WindowViewModel`)
- 🎨 **Design tokens** — 7 token families (`Surface`, `Typography`, `Spacing`, `Radius`, `Elevation`, `Animations`, `IconNames`)
- 🧪 **1800+ unit tests + 4 XCUITest + bug-scan gate**

---

## 📸 Screenshots

> _Add screenshots under `docs/screenshots/` and reference them here._
> Suggested shots: `grid.png` · `immersive.png` · `settings.png` · `markup.png`

---

## 🚀 Build & Run

### Requirements
- **macOS 15.5+** (deployment target; SwiftData `@Observable` + `.searchable` require 14+, but
  a few call sites use macOS 15 APIs)
- **Xcode 16.4 or later** (Xcode 26 supported)
- **Swift 5.0** toolchain

### Build from command line
```bash
cd ImageGallery
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  build
```

### Run unit tests
```bash
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryTests \
  test
```

### Run XCUITest
```bash
xcodebuild \
  -project ImageGallery.xcodeproj \
  -scheme ImageGallery \
  -destination 'platform=macOS' \
  -only-testing:ImageGalleryUITests \
  test
```

### Static analysis (bug-scan + release-gate)
```bash
./bug-scan.py --check              # source-code HIGH gate: 0 is the goal
ruby scripts/release-gate.rb      # project-config gate (sandbox, hardened runtime, entitlements, privacy manifest, CI workflow, pbxproj balance)
```

Open `ImageGallery.xcodeproj` in Xcode and ⌘R to run.

---

## ⌨️ Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| ⌘O | Import photos |
| ⌘N | New folder |
| ⌘⇧N | New folder (alternate) |
| ⌘R | Reset all filters |
| ⌘F | Focus search field |
| ⌘C | Copy to clipboard |
| ⌘⇧E | Share (NSSharingServicePicker) |
| ⌘⇧R | Batch rename (sheet) |
| ⌘⌫ | Delete (to recycle bin) |
| ⌘Z / ⌘⇧Z | Undo / Redo |
| ⌘0–⌘5 | Clear / set rating 1–5 |
| ⌘+ / ⌘- | Zoom thumbnails in/out |
| ⌘0 | Reset zoom |
| ⌘Y | Quick Look (immersive) |
| ⌘[ / ⌘] | Previous / next photo |
| ⌘↩ | Open immersive viewer |
| ⌘, | Settings (Preferences window) |
| ⌘⌃S | Toggle sidebar |
| ⌘⌃D / ⌘I | Toggle detail panel |
| Esc | Cancel selection / close immersive |

---

## 📁 Project Layout

```
ImageGallery/
├── ImageGallery.xcodeproj/        # Xcode project (PBX, schemes)
├── ImageGallery/                  # Production source (~113 files)
│   ├── ImageGalleryApp.swift      # @main, AppDelegate, ModelContainer, commands
│   ├── ImageGalleryUndoManager.swift
│   ├── ImageLoader.swift          # async thumbnail loader
│   ├── ThumbnailCache.swift       # NSCache (400 MB / 1500 entries LRU)
│   ├── RecentPhotosStore.swift    # File > Open Recent
│   ├── SwiftDataLogging.swift     # saveWithLog / fetchFirst wrappers
│   ├── DesignTokens.swift         # 7 token families
│   ├── Localizable.xcstrings      # zh-Hans / zh-Hant / en
│   ├── Services/                  # PhotoStorage, RecycleBinService, CrashReporter
│   ├── Models/                    # @Model entities + ViewModels + stats
│   └── Views/                     # SwiftUI views, gestures, sheets
├── ImageGalleryTests/             # 67 files, 1800+ tests (Swift Testing)
├── ImageGalleryUITests/           # 4 smoke tests + 1 sample image
├── bug-scan.py                    # Python source-code static gate (HIGH = 0)
├── scripts/release-gate.rb        # Ruby project-config gate (V6.95.0+: sandbox, hardened runtime, entitlements, privacy manifest, CI workflow, pbxproj balance)
├── docs/                          # bug-scan baseline + per-version audits
├── .github/workflows/test.yml     # CI: bug-scan → build → test → uitest
└── .github/workflows/release.yml  # V6.95.0+: tag v* → archive → notarize → GitHub Release (.dmg + .zip)
```

See [ARCHITECTURE.md](./ARCHITECTURE.md) for the full design doc.

---

## 🧪 Testing

See [TESTING.md](./TESTING.md) for the layered strategy.
Quick recap:
- **Unit tests** (Swift Testing) — pure functions: `PhotoStats`, `MultiSelectMath`, `SelectionState`,
  `GridLayout`, `MasonryMath`, `BatchRenameTemplate`, `RecycleBinService`, `UserSettings`
- **XCUITest** — 4 smoke flows (launch / import / select+delete / undo)
- **bug-scan.py** — static gate, HIGH > 0 fails the PR

---

## 🤝 Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md). TL;DR:
1. Branch from `master`
2. Use the PR template
3. Run `bug-scan.py --check` and the full test suite locally
4. Keep commits atomic and prefixed with the version tag (`V6.85 …`)
5. Inline `V6.x.y: …` rationale comments for any non-obvious change

---

## 🔒 Security

See [SECURITY.md](./SECURITY.md) for the supported versions,
reporting process, and threat model.

---

## 🔄 Opening a PR

Use the [PR template](./.github/PULL_REQUEST_TEMPLATE.md). Make sure
`bug-scan.py --check` and the test suite pass before requesting review.

## 🐛 Reporting Bugs

Use the [bug report template](./.github/ISSUE_TEMPLATE/bug_report.md).
Include:
- macOS version and Xcode version
- `~/Library/Logs/ImageGallery/` crash log (if any)
- Steps to reproduce

---

## 📜 License

[MIT](./LICENSE) — see the file for the full text.

---

## 📝 Changelog

See [CHANGELOG.md](./CHANGELOG.md) for the version history (V3.5.18 → V6.84).

## 🩺 Architecture audit

The project received a full architecture audit on 2026-06-27. See
[docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md](./docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md)
for the V2 report (A. overview / B. gap inventory / C. priority remediation plan,
total 34 items C1–C34). Health score after V6.95.0+ fixes: **8.7 / 10** —
sandbox + hardened runtime + notarization + privacy manifest + release gates all
shipped (V6.95.0); 5 follow-up refactors shipped (V6.95.1).

## 📖 Documentation index

| Document | Purpose |
| --- | --- |
| [ARCHITECTURE.md](./ARCHITECTURE.md) | How the code is organized, why it is built this way |
| [CHANGELOG.md](./CHANGELOG.md) | Every `V<x.y>` change with rationale |
| [CONTRIBUTING.md](./CONTRIBUTING.md) | How to contribute, PR checklist, release process |
| [TESTING.md](./TESTING.md) | How to run / add tests, test architecture |
| [SECURITY.md](./SECURITY.md) | Vulnerability reporting, threat model |
| [docs/ROADMAP.md](./docs/ROADMAP.md) | What's done, what's planned (v1.0.0 → v1.2.0+) |
| [docs/TROUBLESHOOTING.md](./docs/TROUBLESHOOTING.md) | Common build / runtime / CI issues and fixes |
| [docs/adr/](./docs/adr/) | Architecture Decision Records (cross-cutting decisions) |
| [docs/audit/](./docs/audit/) | Full code audits (V1 + V2) and sandbox regression checklist |
