# ADR 0003 — pbxproj `DEVELOPMENT_TEAM` placeholder for CI, override locally via xcconfig

**Status**: Accepted (V6.95.1, 2026-06-28)

**Context** — The release pipeline (`ADR 0001`) needs to know the Apple Developer Team ID at `xcodebuild archive` time. There are 3 candidate homes for this value:

1. **pbxproj directly** — `DEVELOPMENT_TEAM = "ABCDE12345";` in XCBuildConfiguration blocks
2. **`Config/Team.xcconfig`** — separate file referenced by `baseConfigurationReference`
3. **Environment variable** — `DEVELOPMENT_TEAM=ABCDE12345 xcodebuild ...` (no project change)

V6.95.0 originally chose option 1, hardcoding `"ABCDE12345"` in pbxproj. This worked for CI (which always had the value) but **broke local builds** for any developer who did not have a signing identity registered with that exact Team ID — Xcode showed "No Accounts" and "No signing certificate" errors. The pbxproj value is also inflexible: changing it requires editing a 4000-line plist (risky for fork contributors).

**Decision** — Two-part design:

- **pbxproj** keeps `DEVELOPMENT_TEAM = "";` (empty placeholder) for both Debug + Release XCBuildConfiguration blocks, with `CODE_SIGN_STYLE = Manual;` so Xcode does not auto-attempt signing with a missing identity
- **`ImageGallery/Config/Team.xcconfig`** (created in V6.95.1, see roadmap C18) is the single source of truth for the 10-char Team ID, e.g. `DEVELOPMENT_TEAM = ABCDE12345;`
- **Local dev** with no Team ID: leave `Team.xcconfig` value empty (`DEVELOPMENT_TEAM = ;`) and Xcode ad-hoc signs with no Team — build works, no Gatekeeper pass needed
- **Local dev** with own Team: edit `Team.xcconfig` only, do not touch pbxproj
- **CI release**: `release.yml` reads `pbxproj` value (the placeholder) **and** falls back to `Team.xcconfig` value; if both empty → fail fast

**Consequences**

Positive:
- Local build works for any developer without Apple ID / signing setup
- Fork contributors change one file (`Team.xcconfig`), not pbxproj
- CI still has a single value to verify (`release-gate.rb` Gate 7)
- The pbxproj stays a structure-only file (XCBuildConfiguration list, no business values)

Negative:
- Two places to keep in sync (mitigated by `release-gate.rb` Gate 7 fail-fast)
- `Team.xcconfig` must be `gitignore`d or contain only a placeholder (otherwise leaking Team ID is a security incident — Apple ID + Team can be used to issue certificates)

**When to reconsider**

- If we add a second build configuration (e.g. Staging) that needs different Team IDs — split into `Config/Team-Dev.xcconfig` + `Config/Team-Prod.xcconfig` with `baseConfigurationReference` per config
- If Apple ships a way to inject build settings without modifying the project file — evaluate

**See also**

- `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md` C18 (Default .xcconfig files — current state)
- `scripts/release-gate.rb` Gate 7 (`C8-releaseyml-check_team`)
- `ImageGallery/ImageGallery.entitlements` — sandbox entitlements still hardcoded (intentional, see audit)
