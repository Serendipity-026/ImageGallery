# Contributing to ImageGallery

Thanks for your interest in contributing. This document covers everything
you need to send a high-quality pull request that lands quickly.

> **TL;DR** — branch from `master`, prefix commits with `V<x.y>`, run
> `./bug-scan.py --check` and the full test suite locally, fill in the
> PR template, link an issue.

---

## Table of contents

1. [Code of conduct](#code-of-conduct)
2. [Before you start](#before-you-start)
3. [Repository layout](#repository-layout)
4. [Development workflow](#development-workflow)
5. [Coding standards](#coding-standards)
6. [Commit message convention](#commit-message-convention)
7. [Testing requirements](#testing-requirements)
8. [Static analysis (bug-scan)](#static-analysis-bug-scan)
9. [Submitting a pull request](#submitting-a-pull-request)
10. [Release process](#release-process)

---

## Code of conduct

See [`.github/CODE_OF_CONDUCT.md`](./.github/CODE_OF_CONDUCT.md) —
Contributor Covenant v2.1. Be respectful, assume good faith,
disagree on technical merits, never on people.

---

## Before you start

- **Check existing issues** — search for `is:open` to see if the work is already
  tracked. If not, file a new issue describing the bug or proposal before
  writing code (so we can discuss approach and avoid duplicate effort).
- **Read [ARCHITECTURE.md](./ARCHITECTURE.md)** to understand the MVVM layout,
  sub-model boundaries, and SwiftData migration discipline.
- **Read [TESTING.md](./TESTING.md)** to understand the 3-layer test strategy
  (Swift Testing unit / XCUITest / bug-scan).
- Make sure you can build and run the existing test suite locally before
  changing anything (see [README.md](./README.md#从源码构建)).

---

## Repository layout

```
ImageGallery/
├── ImageGallery.xcodeproj/        # Xcode project
├── ImageGallery/                  # Production source — DO NOT mix test code in here
│   ├── App/                       # Entry point (@main), delegates, runtime environment
│   ├── Domain/                    # @Model entities, stats, preferences and shared vocabulary
│   ├── Presentation/              # ViewModels and shared observable state
│   ├── Services/                  # Photo storage, recycle bin, backup, recovery journals
│   ├── Features/                  # Self-contained feature slices (Import, PhotoViewer, Sheet…)
│   ├── UI/                        # Design tokens, reusable components, Accessibility
│   │   └── DesignTokens/          # Spacing / Radius / Typography — authoritative
│   ├── Scenes/                    # Window and Settings scenes, app-level composition
│   └── Localizable.xcstrings      # translations
├── ImageGalleryTests/             # Pure Swift Testing unit tests
├── ImageGalleryUITests/           # XCUITest (one base class + 4 smoke flows)
├── bug-scan.py                    # Python static gate — keep at 0 findings
├── scripts/                       # Static analysis, localization audit, release gate
│   └── scans/                     # One-off audit scanners (not part of the CI gate)
├── docs/                          # bug-scan baseline, audits, ADRs, design notes
└── .github/workflows/test.yml     # CI: bug-scan → build → test → uitest
```

**Important**: when adding a file, drop it into the right folder and let
Xcode's `PBXFileSystemSynchronizedRootGroup` (objectVersion = 77) pick it up
automatically. You do **not** need to edit `project.pbxproj` by hand.

---

## Development workflow

### Branch model

- **`master` is the single long-lived mainline.** Feature work branches from
  it and merges back; do not develop on a second long-lived branch.
- **Keep branches short-lived.** Delete a branch once it is merged. Do not
  keep WIP or snapshot branches around: use commits or `git stash` while work
  is in progress. If a snapshot must be kept for audit, archive the commit as
  an annotated tag (`archive/<topic>-<date>`) before deleting the branch.
- **Remotes.** `origin` is the working remote and is where `master` is pushed
  (`git push -u origin master`). `upstream` points at the original repository
  and is kept read-only for historical reference; its diverged history is not
  merged into or tracked by `master`.

1. **Branch from `master`**:
   ```bash
   git checkout master
   git pull
   git checkout -b V6.85-your-feature
   ```

2. **Make focused commits** — one logical change per commit. Squash WIP commits
   before requesting review. Use the [commit message convention](#commit-message-convention).

3. **Keep diffs reviewable** — aim for < 500 LOC per PR where possible. Large
   refactors should be split into a series of small PRs. The `V6.74` "SwiftUI
   .toolbar rewrite" was deliberately a single PR (–1380 LOC) because the
   split-by-50-LOC pattern had previously been tried 7 times and failed.

4. **Rebase onto `master`** before pushing if you discover new commits upstream.

5. **Verify locally** before requesting review:
   ```bash
   ./bug-scan.py --check           # MUST be 0 HIGH
   xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery \
     -destination 'platform=macOS' build
   xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery \
     -destination 'platform=macOS' test
   ```

6. **Open the PR** using the [PR template](./.github/PULL_REQUEST_TEMPLATE.md)
   and link the issue it addresses.

---

## Coding standards

### Swift style

- **Swift 5.0+** toolchain, **SwiftUI 5+** APIs preferred over AppKit when
  parity exists. Pure SwiftUI `.toolbar` (V6.74) replaced NSToolbar.
- **`@MainActor` + `@Observable` + `final class`** is the standard for
  view-model types. Mark `enum` + `struct` types that cross actor boundaries
  as `Sendable` explicitly.
- **Test targets run under complete strict concurrency with `MainActor`
  default isolation.** `XCTestCase` subclasses stay `nonisolated` (XCTest's
  initializers and lifecycle hooks are nonisolated ObjC entry points); test
  methods, helpers and stored state carry `@MainActor`. `setUp`/`tearDown`
  overrides stay `nonisolated` and enter the main actor with
  `MainActor.assumeIsolated`. `scripts/tests/test_docs_contracts.py` pins
  both test targets to this configuration.
- **`extension View { … }`** for view modifiers (see
  `Views/ContentView+Lifecycle.swift`). Avoid putting more than ~40 parameters
  in a single modifier — SwiftUI body type-check time degrades non-linearly.
- **One type per file** unless the file is a thin wrapper (e.g. a 2-line
  `GridLayout.Row` alongside `GridLayout`).
- **No magic numbers** — use the `DesignTokens` enums (`Spacing.md`,
  `Radius.thumb`, `Animations.standard`, etc.). If a value is genuinely
  one-off, leave a comment explaining why it's not tokenized yet.
- **No raw `print` / `NSLog` in production** — use the `Logger.swiftData`,
  `Logger.imageIO`, `Logger.recycleBin`, `Logger.importer` subsystems. The
  `bug-scan.py` HIGH gate flags `print(` and `NSLog(`.
- **No `try!` in production paths** unless you can prove the call site can
  never throw at runtime (`Bundle.main.url(forResource:)`). `#Preview` bodies
  and `#if DEBUG` scaffolding are exempt; use `do / catch` + `Logger.X.error`
  + toast everywhere else.
- **Format check** — `scripts/lint-swift-format.sh` runs
  `swift-format lint --strict` in read-only mode. The CI `Build and Test` job
  lints the Swift files changed by every push or pull request
  (`--changed-since <base>`, falling back to `--head-commit`), so changed files
  must be clean; run it locally before pushing. `--all` lints the legacy tree
  and is advisory. Configuration lives in `.swift-format` (4 spaces, 120
  columns). It never rewrites sources.
- **No bare `catch { }` blocks** that swallow errors silently. Always
  log via `Logger.<subsystem>.error` and either surface a toast or
  propagate.

### Debug and Release security posture

The project requires **Xcode 26 or newer** (`objectVersion = 77`); CI runs the
build job on `macos-26-intel`.

Debug builds disable App Sandbox and Hardened Runtime
(`ImageGallery-Debug.entitlements`) so the local test runner can inject into
the app. That is a **development convenience, not the shipping configuration**.
Release builds enable both and `scripts/release-gate.rb` validates Release
only; see [TESTING.md §1.1](./TESTING.md#11-本机可运行性debug-与-release-的签名差异).

Before every release candidate, manually verify under the **Release** build
that managed-library file access, AppleScript integration and security-scoped
bookmarks work, and record the outcome in the
[release checklist §4.2](./docs/v1.0-release-checklist.md#42-release-配置功能验证必做).

### macOS native design language

Restoring the native macOS feel is a hard requirement, not a final polish pass:

- **Layout** — use `NavigationSplitView` with `.sidebar`, system toolbars and
  the `Settings` scene. Do not invent custom "toolbar-like" chrome.
- **Typography** — use semantic `Typography` tokens (`.body`, `.subheadline`,
  `.caption`, …) so Dynamic Type works. Add `.monospacedDigit()` for counters.
  Never use `.rounded` or a hardcoded `Font.system(size:)` for text.
- **Controls** — prefer system controls (`Picker`, `Button`, `ControlGroup`,
  semantic `Color(nsColor: .system*)`). Custom-drawn controls need a concrete
  capability gap and review. Do not resurrect hand-rolled popovers that imitate
  `NSMenu`; a retired implementation had custom CALayer row highlights and a
  delayed dismiss, and none of it survives in production.
- **Status colors** — resolve status tints through `Surface.success`,
  `Surface.error`, `Surface.warningOrange` and friends, not `Color.green`,
  `Color.red` or `Color.orange`. Fixed palette colors ignore Increase Contrast.
- **Motion** — every animation goes through `Animations.resolved(_,reduceMotion:)`
  and `contentTransition(.identity)` when `accessibilityReduceMotion` is set.
  No decorative springs, scale bounces or gratuitous transitions.
- **Accessibility** — preserve AX labels/hints, keyboard navigation and focus
  rings; native behavior must also be the accessible behavior.

Static contracts for these rules live in `scripts/tests/test_static_scan_contracts.py`.

### File header convention

Every Swift file starts with a 3–8 line English comment block:

```swift
//
//  FileName.swift
//  ImageGallery
//
//  Short description.
//
//  V6.85: Why this file exists / what changed in this version
//  V6.62: Removed dead code (-32 LOC)
//  …
```

When you change a file, append a line under the existing header — never
delete history unless removing dead code.

**Comment language.** New code, file headers and doc comments are written in
English. User-facing text goes through `Copy` / the String Catalog, never raw
literals in source. `scripts/check-comment-style.py` requires new files
(anything outside `scripts/comment-style-baseline.json`) to carry the standard
header and English-only comments. The baseline only shrinks ("touch and repay"):
when you substantially change a legacy file, add the standard header, translate
its comments to English, and remove it from the baseline. Run
`python3 scripts/check-comment-style.py --stats` to see the backlog tracked in
[docs/quality/engineering-health.md](./docs/quality/engineering-health.md).

**`@unchecked Sendable`.** Every declaration carries a `// Sync discipline:`
comment naming the lock, queue or isolation domain that protects its shared
state. Reviewers check the comment whenever the declaration changes. The same
script gates this for all production Swift files.

### View decomposition

- A single SwiftUI `View` body should stay under **~200 lines**; otherwise
  Swift's type-check time spikes. Decompose into:
  - `@ViewBuilder` computed properties (`var fooRow: some View`)
  - Sub-views in the same file (`private struct FooSubView: View`)
  - Extension files (`Views/ContentView+Lifecycle.swift`)
- Use the `Views/SomeThing.swift` for primary views, `Views/SomeThing+Thing.swift`
  for sub-extensions.

### State management

- **Single source of truth per concern** — `model.grid.selection`,
  `model.grid.searchText`, `model.settings.trashRetentionDays`. Never
  duplicate state into a `ContentView @State`.
- Use `Bindable(model.grid).field` for `Binding<T>` projections into
  sub-views.
- For `ObservableObject` (deprecated path), use `@State` + `@Observable`
  shadow, **not** `@ObservedObject` (V5.52 migration).

### SwiftData

- New `@Model` field → **freeze the shipped schema first** (V8), then add a
  new `VersionedSchema` (V9) plus exactly one adjacent stage in
  `Models/ImageGalleryMigrationPlan.swift`. See
  `docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md`.
- Only the current version (`ImageGalleryCurrentSchema`, V8) may list live
  top-level classes; older versions must own frozen snapshots. Listing live
  classes in a released version rewrites its checksum on any model edit: on
  2026-11-18 that made the store unreadable with `unknownDataStoreSchema`.
  Versions V1–V7 and their snapshots were deleted on 2026-11-30, so today there
  is exactly one versioned schema and no migration stages.
- Use `modelContext.saveWithLog()` and `modelContext.fetchFirst(…)` —
  never raw `try? modelContext.save()` (silent data loss).

### Localization

- All user-facing strings → `Copy.<Area>.<key>` (e.g. `Copy.Panel.selectedCount`; areas are nested namespaces `AI / Accessibility / Action / Batch / Detail / LocalVision / Models / Panel / Settings / Feedback / Import / Library / Navigation`, declared in `Domain/Localization/Copy/Copy.swift` and extended in the matching `Copy+*.swift` files).
- New keys are auto-extracted into `Localizable.xcstrings` by Xcode.
- Tests in 3 locales: `zh-Hans` (default), `zh-Hant`, `en`. Add `ja-JP`
  when the locale arrives.

### Dependencies

- **No third-party Swift Package dependencies** — the project is intentionally
  zero-dependency for build reproducibility and notarization simplicity.
- Only Apple frameworks: SwiftUI, AppKit, SwiftData, Combine, os.Logger,
  ImageIO, CryptoKit, AVFoundation, UniformTypeIdentifiers, PencilKit (future).

---

## Commit message convention

This project uses **in-commit `V<x.y>` prefixes** rather than git tags
for the 600+ in-flight versions. Format:

```
V6.85 short summary — what + why

Optional body: bullet list of sub-changes, link to issue, cite prior version.

V6.85: this exact line in the file's header comment.
```

Examples (from the actual git log):

```
V6.84 Toolbar 升级 — .toolbarBackground(.bar) + .toolbarRole(.editor) + 抽 toolbarContent @ToolbarContentBuilder
V6.74.6 删 marquee selection hint 浮层 (用户报有时候会弹出来拖动框选多张照片)
V6.68 Q9 错误处理统一 + Q8 Schema V3 ROLLBACK
V6.62 P4 dead code cleanup + P3 try? 收口 — 净 -759 LOC, 2 critical fix
```

Rules:
1. **Prefix with `V<x.y[.z]>`** — used by the changelog generator and CI
   to bucket commits.
2. **Imperative mood, Chinese or English** — match the existing log style
   (predominantly Chinese with English technical terms).
3. **One line, ≤ 100 chars** preferred. Body is optional.
4. **No "WIP" or "fix typo" commits** — squash before pushing.
5. **Tag the PR** with the highest `V<x.y>` in its commits.

When you tag a commit with `V6.85`, also update the corresponding
`@Model` schema version (if applicable) and the bug-scan baseline.

---

## Testing requirements

Every PR must:

1. **Pass all existing unit tests** (`xcodebuild ... test`).
2. **Add unit tests for new pure-function logic** in `ImageGalleryTests/`.
   See [TESTING.md](./TESTING.md) for the strategy. Pure functions
   (`static func` in `enum PhotoStats`, `MultiSelectMath`, `SelectionState`,
   `BatchRenameTemplate`, etc.) are the easiest to cover.
3. **Add XCUITest smoke coverage** for new user-visible flows (one
   `func test_xxx` in `ImageGalleryUITests/`).
4. **Add inline `V<x.y>:` rationale comments** in any file you change.
5. **Run bug-scan locally**:
   ```bash
   ./bug-scan.py --check
   ```
   Output must be `0 HIGH findings`. New HIGH patterns found by your PR
   must be either fixed or marked `bug-scan-allow:` with justification.
6. **Latest commit passes the runtime gate** — attach the `test` workflow
   run URL (the `Build and Test` job runs `ImageGalleryTests` under both the
   `Simplified Chinese` and `English` test-plan configurations and uploads
   `xcresult-<run_id>`). This applies to refactor, governance and docs commits
   too; static gates alone do not prove runtime behavior. For user-visible
   changes, run `scripts/run-ui-smoke.sh` in a graphical session (or trigger the
   `ui-test` workflow) and record the outcome.

Test naming convention:
- `test_<thing>_<expectedBehavior>` for the happy path
- `test_<thing>_<edgeCase>` for boundary conditions
- Group related tests by `@Suite` (Swift Testing) or `class XxxTests: XCTestCase` (XCTest)

---

## Static analysis (bug-scan)

`bug-scan.py` is a Python 3 static analyzer that looks for:

| Severity | Patterns |
| --- | --- |
| **HIGH** | `fatalError` outside NSCoding boilerplate, `try!` outside `#Preview` / `#if DEBUG` scaffolding, empty `catch {}` blocks, debug `print(` / `NSLog(` in production code |
| **MED** | `as!` casts, `!` force unwrap, `DispatchQueue.main.async` outside `init` patterns |
| **LOW** | Inline literals where tokens exist, missing `// MARK:` separators |

Run locally before pushing:

```bash
./bug-scan.py             # full markdown report
./bug-scan.py --check     # exit 1 if HIGH > 0 (CI gate)
./bug-scan.py --baseline   # write docs/bug-scan-baseline.md
./bug-scan.py --json      # machine-readable for CI
```

The scanner skips code inside `#if DEBUG` blocks and exempts `try!` inside
`#Preview` bodies; everything else in `ImageGallery/` is production code. It
only reports `catch` blocks whose body is genuinely silent (`{}`, bare
`return`, `return nil`); returning the caught error is not a finding.

To add a new pattern, edit the `Pattern(...)` table at the top of
`bug-scan.py`. Use `bug-scan-allow:` on the same line for documented
exceptions (see `ImageGalleryApp.swift:246` for the canonical example).

### Release-pipeline gate (V6.95.0+)

`scripts/release-gate.rb` is a complementary Ruby script that checks the
**project configuration** (the things `bug-scan.py` doesn't see):

- App Sandbox enabled in `pbxproj`
- Hardened Runtime enabled in `pbxproj`
- `ImageGallery.entitlements` exists and is referenced via
  `CODE_SIGN_ENTITLEMENTS`
- `ImageGallery/PrivacyInfo.xcprivacy` exists (App Store 2024-05 policy)
- `.github/workflows/release.yml` declares the notarization pipeline
- `project.pbxproj` bracket balance is intact (hand-edits don't break it)

Run locally before pushing release-blocking changes:

```bash
ruby scripts/release-gate.rb      # 0 = all gates pass, 1 = at least one failed
```

The CI workflow (`.github/workflows/release.yml`) runs this script before
`xcodebuild archive`, so a failed gate blocks the release build before any
signing or notarization cost is incurred. To add a new gate, append a new
`add_check(...)` block to the script — keep the `Why:` / `Fix:` strings
actionable so a fresh contributor can self-serve.

---

## Submitting a pull request

1. **Use the PR template** at `.github/PULL_REQUEST_TEMPLATE.md` — it will
   auto-populate when you open the PR.
2. **Link the issue** with `Closes #<n>` or `Refs #<n>`.
3. **Add screenshots** for any visual change (toolbar, immersive, markup).
4. **Add before/after benchmarks** for any perf-sensitive change
   (`V6.59` / `V6.38.0` are good references).
5. **Wait for CI green** — `bug-scan`, `build`, `test`, `uitest` must all pass.
6. **Request a reviewer** who is familiar with the touched module. The
   `CODEOWNERS` file (when it lands) will auto-assign.
7. **Squash to ≤ 5 commits** before merge unless reviewer requests history.
8. **After merge**, update the in-file header comments in any file you
   touched to point at the new `V<x.y+1>`.

### PR title format

Same as commit prefix: `V6.85 short summary — what + why`.

### PR checklist (auto-included in the template)

- [ ] `bug-scan.py --check` returns 0 HIGH
- [ ] `ruby scripts/release-gate.rb` returns 0 (only required when touching `pbxproj`, entitlements, privacy manifest, or `release.yml`; V6.95.1 后 7 gates)
- [ ] `xcodebuild ... build` succeeds
- [ ] `scripts/lint-swift-format.sh` is clean for the changed Swift files (enforced incrementally in CI)
- [ ] Latest commit passed the `test` workflow runtime job — run URL / xcresult attached (required for governance/refactor commits too)
- [ ] `xcodebuild ... test` passes (CI runs `ImageGalleryTests` in both zh-Hans and en test-plan configurations)
- [ ] UI smoke ran for user-visible changes (`scripts/run-ui-smoke.sh`) or N/A with reason
- [ ] `xcodebuild ... -only-testing:ImageGalleryUITests test` passes
- [ ] New code has unit tests (pure functions) or XCUITest (UI flows)
- [ ] No raw `print` / `NSLog` — use `Logger.<subsystem>`
- [ ] No `try!` in production paths (only `#Preview` / `#if DEBUG` scaffolding)
- [ ] No bare `catch {}` — log via `Logger`
- [ ] New Swift files have the standard header and English comments; new `@unchecked Sendable` declarations state their sync discipline
- [ ] Inline `V<x.y>:` comment added for any non-obvious change
- [ ] User-facing strings moved to `Copy.<Area>.<key>` for i18n
- [ ] New `@Model` field → schema version + migration plan updated

---

## Release process

This is a single-developer project, so the release process is intentionally
lightweight — but **the entire notarization pipeline is automated**
(since V6.95.0). You do **not** manually run `xcrun notarytool`.

### One-time setup (per Apple Developer account)

Add these GitHub Actions secrets at
`Settings → Secrets and variables → Actions`:

| Secret | Value |
| --- | --- |
| `APPLE_TEAM_ID` | 10-char developer team ID (Apple Developer portal → Membership) |
| `APPLE_ID` | Apple ID email used for notarization |
| `APPLE_ID_PASSWORD` | App-specific password from <https://appleid.apple.com/account/manage> |
| `APPLE_CERT_P12_BASE64` | `Developer ID Application` cert exported as `.p12`, base64-encoded: `base64 -i cert.p12 | pbcopy` |
| `APPLE_CERT_P12_PASSWORD` | Password you set when exporting the `.p12` |
| `APP_SIGNING_IDENTITY` | e.g. `Developer ID Application: Your Name (TEAMID)` |

The workflow reads credentials in three states: **all six present** signs with
`Developer ID Application` and notarizes; **none present** produces an ad-hoc
build whose release notes carry the first-launch steps; **a partial set fails
the run**, because a half-filled secret list is someone forgetting one, and a
silent downgrade would make an unsigned build look signed. The repository keeps
the project-level team empty and does not require a developer-specific Team ID
in source control. Its temporary keychain uses a per-run generated password.

### Cutting a release

1. **Pick the next version** by inspecting recent `V<x.y>` commit tags
   and the most recent release tag.
2. **Update `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`** in
   `ImageGallery.xcodeproj/project.pbxproj`.
3. **Update `CHANGELOG.md`** with the new version's section.
4. **Tag the merge commit** with `git tag -a v1.x.y -m "..."` then
   `git push origin v1.x.y`.
5. **GitHub Actions takes over**:
   - `ruby scripts/release-gate.rb` (must pass)
   - `xcodebuild ... archive` (Release config, signed with `APP_SIGNING_IDENTITY`)
   - `xcrun notarytool submit --wait` on the archived `.app` (≈ 2–10 minutes)
   - `xcrun stapler staple` on the `.app`, **before** the dmg and zip are built,
     so both packages carry the ticket offline
   - `softprops/action-gh-release@v2` uploads `.dmg` + `.zip` + the browser
     extension zip to a new GitHub Release at `v1.x.y` with auto-generated notes.
6. **Manual dry runs**: trigger via *Run workflow* on `master` and tick
   *dry_run* to skip the `notarytool submit` step — useful for verifying
   archive + signing before burning an actual notarization attempt. Dry runs
   do not create a GitHub Release.

After release, bump `MARKETING_VERSION` to the next `.0` placeholder
(e.g. `1.0` → `1.1` after `1.0.0` ships) so local builds have a
distinct version.

### Before a Developer ID certificate exists

A tag still produces a download. The build is ad-hoc signed: the signature is
valid, so the app is not "damaged", but there is no notarization ticket, so
every download carries the quarantine flag and macOS blocks the first launch.
The workflow writes both ways around it into the release notes, and
`docs/install.md` repeats them for people who arrive at the repository instead
of the release page.

Adding the six secrets later needs no code change — the next tag is signed and
notarized. Reuse of the same version number is not an option, so bump it.

---

## Questions?

Open an issue with the **question** label, or email
[developer@imagegallery.local](mailto:developer@imagegallery.local).
