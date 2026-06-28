# Roadmap

> Single source of truth for what's planned and what's done. Derived from
> [`docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md`](audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md)
> section C.5. Every item here is traceable to an audit C-item.

---

## v1.0.0 — Public release (V6.95.0 + V6.95.1)

**Status**: 🟡 Code complete, awaiting C7 sandbox regression test (7/7 PASS)

**Scope**: ship a notarized, hardened-runtime, sandboxed macOS app to GitHub Releases.

| Item | Audit ref | Status |
|---|---|---|
| App Sandbox + entitlements | C1 | ✅ V6.95.0 |
| Hardened Runtime | C2 | ✅ V6.95.0 |
| Code Signing (DEVELOPMENT_TEAM placeholder) | C3 | ✅ V6.95.0 |
| Notarization CI | C4 | ✅ V6.95.0 |
| Privacy Manifest | C5 | ✅ V6.95.0 |
| Static release gates (7/7 PASS) | C6 | ✅ V6.95.0 + V6.95.1 part 4 |
| DEVELOPMENT_TEAM value filled | C8 | ✅ V6.95.1 part 4 |
| **Sandbox manual regression test** | **C7** | **🔴 Awaiting user, 30-60 min** |

**Release command** (after C7 PASS):
```bash
git tag -a v1.0.0 -m "V6.95.0 + V6.95.1: Release pipeline + sandbox + audit refactors"
git push origin v1.0.0
# GitHub Actions: archive → notarize → staple → GH release (.dmg + .zip)
```

---

## v1.0.1 — Bug-fix only (1-2 weeks after v1.0.0)

**Scope**: address real-world bugs found in v1.0.0 user reports. No architecture changes.

| Item | Audit ref | Status |
|---|---|---|
| `.github/CODE_OF_CONDUCT.md` independent file | C15 | ✅ V6.95.1 part 1 |
| UserDefaults keys centralized | C22 | ✅ V6.95.1 part 1 |
| Logger subsystem centralized | C23 | ✅ V6.95.1 part 1 |
| `release-gate.rb` Gate 7 (pbxproj dev_team regression defense) | (V6.95.1 part 4) | ✅ |
| Fix any v1.0.0 crash reports | TBD | 🔴 v1.0.0 found bugs |

---

## v1.1.0 — Architecture polish + test coverage (1-2 months after v1.0.0)

**Scope**: 4 PRs, each < 500 LOC. Each addresses an audit-identified weakness.

| Item | Audit ref | Priority | Description |
|---|---|---|---|
| Tag / GridViewModel / batch-ops / rename tests | C10 | P1 | 4 new test files, business-core coverage 30% → 80% |
| PhotoStats test coverage | C19 | P1 | Audit thought 0 tests existed; actually 68. Add 2 more for the last 2 untested public methods |
| Implement security-scoped bookmarks | C24 | P1 | ✅ **V6.95.2** — `SecurityScopedBookmark` 封装层 + `Settings.importLocationBookmark` 字段 + 4 种错误分类; 详见 CHANGELOG V6.95.2. C7 沙盒真机验证仍待跑 (新增 C7-8 项建议) |
| Error handling unification | C21 | P1 | One `AppError` protocol + one `model.errorPresenter` singleton. Collapse the 3 currently-mixed error presentation patterns |

---

## v1.1.1 — v1.1.x — Continuous refactoring (2-3 months after v1.1.0)

**Scope**: low-risk refactors identified in audit but not yet done.

| Item | Audit ref | Priority | Description |
|---|---|---|---|
| Large view decomposition | C11 | P1 | PhotoGridView 776 LOC, DetailView 762, SidebarView 632, PhotoThumbnailView 624 → extract 3-5 sub-views each, < 200 LOC each |
| `Copy.swift` decomposition | C17 | P2 | 899 LOC split into `Copy.Error` / `Copy.Action` / `Copy.Prompt` / `Copy.Message` (4 × ~250 LOC). Better i18n review surface |
| Default `.xcconfig` files | C18 | P2 | `Config/Debug.xcconfig` + `Config/Release.xcconfig` extracting `CLANG_WARN_*`. Reduce pbxproj noise |
| Backup / Export entire library | C14 | P1 | `ExportService.exportAll()` — zip the whole Photos/ folder + store.sqlite for full-library backup |

---

## v1.2.0 — Product iteration (quarterly after v1.1.0)

| Item | Audit ref | Priority | Description |
|---|---|---|---|
| Snapshot tests for Views | C12 | P2 | Either `swift-snapshot-testing` (SPM dep decision required) or hand-rolled `ViewInspector` style assertions |
| Multi-window support | C20 | P2 | `WindowGroup(for: Photo.self)` — open a specific photo in its own window |
| Auto-update | C13 | P2 | Sparkle (SPM dep) vs hand-rolled version check. Decision pending |
| ja-JP localization | C28 | P2 | xmllint key coverage check + add Japanese strings |
| Performance profiling | C30 | P3 | Instruments Time Profiler on 5k+ library scenario. Identify hot spots |
| Accessibility audit | C29 | P3 | Accessibility Inspector pass over grid / detail / settings |
| URL scheme `imagegallery://` | C31 | P2 | `CFBundleURLTypes` for `imagegallery://open?photo=<uuid>` deep links |
| CI benchmark | C25 | P3 | `swift-benchmark` to catch performance regressions |
| Move to SPM package | C26 | P3 | Split core model/utility into a SwiftPM package. Re-design required |
| DocC API documentation | C27 | P3 | `///` doc comments on all public types + `swift build --generate-documentation` |

---

## Telemetry (opt-in)

| Item | Audit ref | Description |
|---|---|---|
| Anonymous usage statistics | C32 | Settings → Privacy → Send anonymous usage stats. Sentry/Crashlytics — dep decision required |

**Status**: P3, not planned in next 6 months. Privacy-conscious users form a core part of the target audience; adding telemetry requires careful design + opt-in enforcement.

---

## Compliant / informational

| Item | Audit ref | Status |
|---|---|---|
| THIRD_PARTY_NOTICES.md | C33 | ✅ Implicit: project is zero-dep per ADR 0002. Add the file as a one-line "Zero third-party dependencies" statement when convenient |
| Universal binary (arm64 + x86_64) | C34 | Pending. `BUILD_ARCHS = "arm64 x86_64"` + `lipo` merge. Apple Silicon-only is fine for now (>= 95% of Macs in 2026); revisit when Intel share stops shrinking |

---

## Recently shipped

| Version | Date | Highlights |
|---|---|---|
| V6.95.1 part 4 | 2026-06-28 | C8 release.yml extraction bug fix + Gate 7 regression defense |
| V6.95.1 part 3 | 2026-06-27 | C8 DEVELOPMENT_TEAM filled (ABCDE12345) |
| V6.95.1 part 1 | 2026-06-27 | C15 (CODE_OF_CONDUCT) + C22 (UserDefaultsKeys) + C23 (Log.swift) |
| V6.95.0 | 2026-06-27 | C1-C6 + 10 bug fixes (NSLog cleanup, hash off main thread, eraser pixel clearing, observer leak, etc.) |
| V6.94.x | 2026-06 | Markup rework, SwiftData store reset for XCUITest |
| V6.74.x | 2026-05 | SwiftUI `.toolbar` replacing NSToolbar (-1380 LOC) |
| V6.62 | 2026-04 | NavigationSplitView 3-column layout |

See [`CHANGELOG.md`](../CHANGELOG.md) for the full history.
