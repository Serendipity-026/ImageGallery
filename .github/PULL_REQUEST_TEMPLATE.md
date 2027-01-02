---
name: Pull Request
about: Use this template for all PRs to ImageGallery.
title: "V<x.y> <short summary>"
labels: ["needs-review"]
---

## Summary

<!-- One paragraph: what does this PR do, and why? Link the issue. -->

**Issue:** Fixes #<n> / Refs #<n>

## Version tag

<!-- The highest V<x.y> in this PR's commits (e.g. V6.85). Used for changelog. -->

`V<x.y>`

## Type of change

- [ ] Bug fix (non-breaking change that fixes an issue)
- [ ] New feature (non-breaking change that adds functionality)
- [ ] Breaking change (fix or feature that changes existing behavior)
- [ ] Refactor (no behavior change)
- [ ] Performance improvement
- [ ] Documentation update
- [ ] Test coverage improvement
- [ ] SwiftData schema migration (see ARCHITECTURE.md)

## Changed files / modules

<!-- List the top 5–10 files you touched and the dominant change. -->
<!-- Format: `path/to/file.swift` — one-line description -->

- `Models/<File>.swift` — …
- `Views/<File>.swift` — …
- …

## Screenshots / recordings

<!-- Required for any visual change. Drag image here or paste Markdown. -->
<!-- Optional for pure refactors. -->

### Before
<!-- screenshot -->

### After
<!-- screenshot -->

## Test plan

<!-- How did you verify the change works? Be specific. -->

- [ ] `./bug-scan.py --check` returns 0 HIGH
- [ ] `xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -destination 'platform=macOS' build` succeeds
- [ ] Latest commit passed the CI runtime tests — attach the `test` workflow run URL / `xcresult-<run_id>` (required for refactor, governance and docs PRs too)
- [ ] UI smoke ran for user-visible changes (`scripts/run-ui-smoke.sh` in a graphical session) or N/A with reason
- [ ] Manually tested in Xcode: <what you clicked / typed / expected to see>

## PR checklist (per CONTRIBUTING.md)

- [ ] No raw `print` / `NSLog` — use `Logger.<subsystem>.error` or `.info`
- [ ] No `try!` in production paths (only in `#Preview` macros or literal `NSRegularExpression`)
- [ ] No bare `catch { }` — log via `Logger`
- [ ] Inline `V<x.y>:` rationale comment added for any non-obvious change
- [ ] User-facing strings moved to `Copy.<key>` for i18n
- [ ] If a new `@Model` field: schema version + migration plan updated
- [ ] If a new design literal in 3+ places: added to `DesignTokens.swift`
- [ ] If a new user-visible shortcut: added to README.md and `Views/ContentKeyboardShortcuts.swift`
- [ ] If behavior changes: `CHANGELOG.md` entry written

## Performance impact

<!-- For any UI / data-layer change, give a before/after if possible. -->
<!-- e.g. "SidebarView body: ~8 O(n) → 2 O(n) for 1k photos (12ms → 3ms)" -->

| | Before | After |
| --- | --- | --- |
| Operation | — | — |
| Time (1k photos) | — | — |
| Allocations | — | — |

*If N/A (e.g. docs change), write "N/A".*

## Risks and rollback

<!-- What could go wrong? How do we detect and roll back? -->

- **Risk**: …
- **Detection**: …
- **Rollback plan**: `git revert` the merge commit (documented in CHANGELOG)

## Screenshots of crash logs (if relevant)

<!-- If this PR fixes a crash, paste the before/after from ~/Library/Logs/ImageGallery/ -->

## Reviewer focus

<!-- What do you want the reviewer to pay particular attention to? -->

- …
- …

---

🤖 Generated with [Codex](https://openai.com/blog/codex-cli). Update
the checklist to match the actual scope of your change.
