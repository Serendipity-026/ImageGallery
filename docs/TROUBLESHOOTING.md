# Troubleshooting

Common build / runtime / CI issues and their fixes. If your problem isn't here,
check the [CHANGELOG](../CHANGELOG.md) for recent changes, or open an issue.

---

## Build errors

### "No signing certificate 'Mac Development' found" / "No Accounts"

**Symptom** — Xcode shows one of:
- `No signing certificate "Mac Development" matching team ID "..." with a private key was found`
- `No Accounts: Add a new account in Accounts settings`

**Root cause** — pbxproj has a `DEVELOPMENT_TEAM` value but your local Mac has no
signing identity for that Team ID.

**Fix** (V6.95.1+, ADR 0003) — pbxproj now has `DEVELOPMENT_TEAM = ""` + `CODE_SIGN_STYLE = Manual`
by default. If you see this error, either:
1. **No Apple ID** (most common during exploration): confirm `CODE_SIGN_STYLE = Manual` and `DEVELOPMENT_TEAM = ""` in pbxproj. Xcode will ad-hoc sign. Build will succeed.
2. **Has Apple ID**: log into Xcode → Settings → Accounts, add your Apple ID. Edit `ImageGallery/Config/Team.xcconfig` to put your 10-char Team ID there.
3. Fork contributor: edit `ImageGallery/Config/Team.xcconfig` only. Do not touch pbxproj.

If pbxproj has a non-empty `DEVELOPMENT_TEAM` value, it means someone reverted ADR 0003. Reset:
```bash
# macOS sed in-place
sed -i '' 's/DEVELOPMENT_TEAM = "[A-Z0-9]*";/DEVELOPMENT_TEAM = "";/g' \
  ImageGallery.xcodeproj/project.pbxproj
sed -i '' 's/CODE_SIGN_STYLE = Automatic;/CODE_SIGN_STYLE = Manual;/g' \
  ImageGallery.xcodeproj/project.pbxproj
plutil -lint ImageGallery.xcodeproj/project.pbxproj  # must say "OK"
```

### "Missing arguments for parameters 'onImport', 'onExport'..." in MainSplitView

**Symptom** — `MainSplitView.swift:67:56 Missing arguments for parameters ...`

**Root cause** — V6.95.0 deleted default closures from `struct ToolbarActions` (so empty actions don't silently swallow taps). If a caller didn't get updated, it now fails to compile.

**Fix** — confirmed fixed in V6.95.1 part 4. If you see this after pulling new code:
```bash
grep "toolbarActions: ToolbarActions" ImageGallery/Views/MainSplitView.swift
# Should be: toolbarActions: ToolbarActions,    (no default value)
# If you see: toolbarActions: ToolbarActions = ToolbarActions(),
#  that's the bug — manually delete "= ToolbarActions()"
```

### "'async' call in a function that does not support concurrency" in ImportViewModel

**Symptom** — `ImportViewModel.swift:172:37 'async' call in a function that does not support concurrency`

**Root cause** — V6.95.0 changed `importPhotos` to `async` (SHA256 off the main thread). Callers that aren't `async` need a `Task { await ... }` wrapper.

**Fix** — confirmed fixed in V6.95.1 part 4. If you see this, the fix is in `confirmSkipDuplicates()` and `confirmImportAllDuplicates()`:
```swift
if !newURLs.isEmpty {
    Task { await importPhotos(urls: newURLs) }
}
```
Do **not** change the function signature to `async` — the calling site is a `() -> Void` closure, and changing it cascades to 6+ files.

### "Main actor-isolated static method 'computeFileHashSync' cannot be called from outside the actor"

**Symptom** — `ImageImporter.swift:103:37 Main actor-isolated static method 'computeFileHashSync(at:)' cannot be called from outside of the actor`

**Root cause** — `ImageImporter` is `@MainActor` (so modelContext ops are safe). `computeFileHashSync` is called from inside `withTaskGroup { group.addTask { ... } }` which runs detached from the main actor.

**Fix** — confirmed fixed in V6.95.1 part 4. The function must be `private nonisolated static func`. Pure file I/O + SHA256, no actor state, safe to mark nonisolated.

### Sandbox build error: "App Sandbox is enabled, but entitlements file is missing"

**Symptom** — Build fails with sandbox/entitlements errors.

**Fix** — confirm `ImageGallery/ImageGallery.entitlements` exists and pbxproj has:
```
CODE_SIGN_ENTITLEMENTS = ImageGallery/ImageGallery.entitlements;
```
If either is missing, re-apply V6.95.0 C1 (audit item C1). Run:
```bash
ruby scripts/release-gate.rb
# Gate 1 (C1-sandbox-enabled) and Gate 3 (C1-entitlements-file) must PASS
```

---

## CI errors

### release.yml: "DEVELOPMENT_TEAM is empty in pbxproj"

**Symptom** — GitHub Actions `Verify DEVELOPMENT_TEAM is set` step fails.

**Root cause (V6.95.1 part 4 fix)** — the old `plutil -extract DEVELOPMENT_TEAM` failed silently because pbxproj has the key twice (Debug + Release blocks). Now uses `grep -m1 -oE 'DEVELOPMENT_TEAM = "[A-Z0-9]+"'`. If the value is genuinely empty, the step fails fast as designed.

**Fix** — fill in `ImageGallery/Config/Team.xcconfig`:
```xcconfig
DEVELOPMENT_TEAM = YOUR10CHARTEAMID;
```

### "Could not extract value, error: No value at that key path"

**Symptom** — `plutil -extract DEVELOPMENT_TEAM raw -o - ...` returns the error above.

**Root cause** — pbxproj has the key in 2 XCBuildConfiguration blocks. `plutil -extract` is single-value.

**Fix** — V6.95.1 part 4 already replaced plutil with grep in release.yml. If you see this error, release.yml was reverted. Reset:
```bash
grep "grep -m1 -oE 'DEVELOPMENT_TEAM" .github/workflows/release.yml
# must find: TEAM=$(grep -m1 -oE 'DEVELOPMENT_TEAM = "[A-Z0-9]+"' ...
# if not, restore from git or re-apply V6.95.1 part 4
```

### `ruby scripts/release-gate.rb` reports `C8-releaseyml-check_team` FAIL

**Symptom** — Gate 7 reports the release.yml check_team is using plutil or missing the grep pattern.

**Fix** — release.yml was reverted. Re-apply V6.95.1 part 4:
```bash
# release.yml check_team step must use grep, not plutil
grep "plutil -extract DEVELOPMENT_TEAM" .github/workflows/release.yml
# 0 matches = good; 1 match = reverted
```

---

## Runtime issues

### App launches but immediately quits

**Symptom** — App icon bounces in Dock, then disappears. No visible error.

**Common causes**:
1. **Sandbox entitlement mismatch** — Run via Xcode (not the .app) and check Console.app for the imagegallery process crash log
2. **SwiftData store corruption** — V6.94.0 added a self-healing reset that should catch this. If it doesn't, the app's data dir (`~/Library/Containers/com.iridescent.ImageGallery/Data`) may have permission issues
3. **Missing `PrivacyInfo.xcprivacy`** — App Store 2024-05 policy rejects, but local launches still work; if Xcode complains, run `ruby scripts/release-gate.rb` to confirm Gate 4 PASSes

### "open()" panel doesn't show recent folders

**Symptom** — Security-scoped bookmarks aren't restoring. (C24 in audit V2, P1 work.)

**Status** — the entitlement is in place (`com.apple.security.files.bookmarks.app-scope`),
but the feature is not yet implemented. This is planned for V1.1.0.

### "importVM" doesn't see the file I dragged in

**Symptom** — Drag-drop to the grid does nothing.

**Checklist**:
1. Is the file a format `ImageImporter` supports? (JPEG / PNG / HEIC / RAW; see `ImageImporter.swift` header for full list)
2. Is the file on a volume the sandbox can read? (USB drives mounted read-only work, but networked SMB may not)
3. Check Console.app for `Logger.importer` errors

---

## Performance issues

### App feels slow on launch with 5000+ photos

**Root cause** — SwiftData cold-load of 5000+ Photo rows is the main cost. This is a known issue (audit V2 item C30, P3 — not yet addressed).

**Workarounds**:
- First launch will be slow; subsequent launches are fast (cache)
- Don't import > 10000 photos in one batch — split into multiple imports

### Memory usage > 2 GB

**Root cause** — Thumbnail cache + active view tree. The `LRUThumbnailCache` (see `ThumbnailCache.swift`) has a hard cap, but if you're scrolling rapidly with a large `thumbnailSize`, the cache may temporarily hold more.

**Workarounds**:
- Reduce `thumbnailSize` in Settings (default 200pt)
- Use a smaller `viewMode` (compact) if your library is > 10k photos

---

## When all else fails

1. **Clean build folder** — Xcode → Product → Clean Build Folder (⇧⌘K)
2. **Delete DerivedData** — `rm -rf ~/Library/Developer/Xcode/DerivedData/ImageGallery-*`
3. **Re-run quality gates** — `ruby scripts/release-gate.rb` (should be 7/7)
4. **Re-run the bug scanner** — `python3 bug-scan.py` (HIGH should be 0)
5. **Check Console.app** — filter by process name `ImageGallery`
6. **Open an issue** — `.github/ISSUE_TEMPLATE/bug_report.md` has a template
