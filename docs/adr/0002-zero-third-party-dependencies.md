# ADR 0002 — Zero third-party dependencies

**Status**: Accepted (project start, reaffirmed V6.95.0)

**Context** — The project's `Package.swift` is empty. All functionality is implemented in-repo:
- Networking: none (no remote sync, no analytics)
- Markdown: none
- JSON: Foundation
- Image loading: `NSImage` / `ImageIO` (system)
- Markup: `NSBezierPath` / Core Graphics (system)
- Logging: `os.Logger` (system)
- Concurrency: Swift Concurrency (system)

**Decision** — Stay zero-dep. The cost of adding a Swift Package is high (SPM resolution, version compatibility, security advisories, supply chain risk, build time, contributor setup), and the benefit is low (no networking = no JSON decoder, no image = no SDWebImage, etc.).

**Consequences**

Positive:
- Trivial to clone + open + build (no `swift package resolve` step)
- No supply-chain risk (every line of code in the binary is in this repo or in Apple SDK)
- No license tracking (no THIRD_PARTY_NOTICES.md required — see C33 in audit V2)
- No version-upgrade churn
- The `bug-scan.py` + `release-gate.rb` security model assumes a closed surface

Negative:
- Re-implementing things Foundation/SwiftUI gives for free (e.g. no `swift-collections` OrderedSet — use Set + sort)
- Contributors can't pull in their favorite library without an ADR
- Some features (e.g. Markdown rendering) are deliberately absent

**When to reconsider**

- If a feature requires substantial work that has a battle-tested library equivalent (e.g. `swift-collections` for Deque) AND the dep is from a major maintainer (Apple / SwiftLint / etc.) AND the dep has no transitive deps
- This is a high bar. The default is **no**.

**See also**

- `docs/audit/ARCHITECTURE-AUDIT-V2-2026-06-27.md` C26 (Move to SPM package — explicitly deferred)
- `CONTRIBUTING.md` — "Zero-dep" principle called out in PR checklist
