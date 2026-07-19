# ADR 0001 — Release pipeline fully automated via GitHub Actions

**Status**: Accepted (V6.95.0, 2026-06-27)

**Context** — Before V6.95.0, every release required a developer to manually:
- run `xcodebuild -archive` locally with their own signing certificate
- submit the .app to Apple via `xcrun notarytool submit` (2–10 min wait)
- staple the ticket via `xcrun stapler staple`
- create a GitHub Release and upload the .dmg

This process is **error-prone** (forget to staple, ship unsigned, certificate expires mid-process) and **non-reproducible** (which Xcode version? which keychain state?).

**Decision** — Move the entire pipeline to `.github/workflows/release.yml` triggered by `git push --tags v*`:
1. `ruby scripts/release-gate.rb` (cheap, no Xcode) — pre-flight config check
2. Validate the six release secrets, import the Developer ID certificate into a per-run temporary keychain, then run `xcodebuild ... archive` with `CODE_SIGN_STYLE=Manual` + `DEVELOPMENT_TEAM` from `APPLE_TEAM_ID`
3. `xcrun notarytool submit --wait` (Apple notarization)
4. `xcrun stapler staple` (attach ticket to .dmg)
5. `softprops/action-gh-release@v2` (upload .dmg + .zip to GitHub Release)

**Consequences**

Positive:
- Releases are reproducible — any contributor with tag push permission can ship
- No local keychain state required for maintainer (only the 6 GitHub Secrets)
- No developer-specific Team ID is committed to the project file
- `release-gate.rb` catches project-config regressions before wasting Xcode build time
- Audit trail in GitHub Actions UI

Negative:
- GitHub Secrets become critical (lose them = can't notarize; rotate carefully)
- Debugging a failed CI release is harder than debugging locally
- 1-time cost: ~30 min to export .p12 + base64 + add 6 secrets (APPLE_TEAM_ID + APPLE_ID + APPLE_ID_PASSWORD + APPLE_CERT_P12_BASE64 + APPLE_CERT_P12_PASSWORD + APP_SIGNING_IDENTITY)

**Alternatives considered**

- *Fastlane* — Rejected: adds SPM dep (project is zero-dep), learning curve for new contributors, more indirection when things break
- *Manual* — Rejected: non-reproducible, single point of failure
- *xcodebuild-only without notary* — Rejected: Gatekeeper shows "unidentified developer" warning to users

**See also**

- `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md` C4 (Notarization CI)
- `ARCHITECTURE.md` § Release pipeline (V6.95.0+)
- `.github/workflows/release.yml`
- `scripts/release-gate.rb`
