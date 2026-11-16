# Security Policy

> Updated: 2026-11-16 — reflects the Safari and Chromium web-image collection
> extensions, web import, the stdio native messaging host, and the URL scheme in
> the current work tree.

## Supported versions

| Version | Supported          |
| ------- | ------------------ |
| 1.0.x   | ✅ Active          |
| < 1.0   | ❌ Pre-release     |

## Reporting a vulnerability

**Please do NOT open a public issue for security problems.**

Email: `security@imagegallery.local` — **placeholder, must be replaced with a
real address before public release** (NP-805, currently blocked on signing and
notarization credentials). Until then, contact the maintainers privately.

When reporting, please include:

1. **Summary** — one-sentence description of the vulnerability
2. **Impact** — what an attacker could achieve (data exfiltration, RCE, DoS, etc.)
3. **Reproduction** — minimal steps to trigger, including macOS version + app build
4. **Affected versions** — which builds you tested against
5. **Disclosure timeline** — your preferred coordinated disclosure window (default: 90 days)

We will acknowledge receipt within 3 business days and provide a remediation plan
within 14 days for confirmed vulnerabilities.

## Security model

ImageGallery is a **single-user, local-first** macOS application. It does not
upload photos and has no telemetry, analytics, auto-update or cloud sync. It is
sandboxed with hardened runtime and has zero third-party dependencies.
`PrivacyInfo.xcprivacy` declares no tracking and no collected data types.

That posture applies to **Release builds, which are the only distributable
artifacts**. Debug builds intentionally run without App Sandbox and without
hardened runtime: the repository signs ad-hoc (no development team or
provisioning profile), and an ad-hoc signed sandboxed app traps at launch, which
makes the test host unusable and blocks the entire test suite locally. Debug
builds also carry `com.apple.security.get-task-allow` so the XCTest bundle can be
injected. `scripts/release-gate.rb` enforces sandbox and hardened runtime on the
Release configuration only, and `TESTING.md` §1.1 documents the split. Never ship
a Debug build.

### Outbound network

The app makes **exactly one kind of outbound request**: after the user confirms
a web-image import, `WebImageDownloadService` downloads one HTTPS image from
the URL supplied by the Safari extension. No other code path uses `URLSession`.
Entitlement: `com.apple.security.network.client` (client only — no listener,
no `network.server`, no Bonjour).

Controls on that path:

- `RemoteImageHostPolicy` allows only `https`, the default port, no embedded
  credentials, no IP literals (including decimal/octal/hex integer forms), and
  rejects `localhost`, `.local`, `.internal`, `.home.arpa`, `.onion`, reserved
  suffixes and known cloud-metadata hostnames. URLs are capped at 2048 bytes.
- Every redirect hop is re-validated. A redirect guard blocks automatic
  following, the loop validates each `Location`, and the final response URL is
  checked again as a second line of defence. Maximum 3 hops.
- Ephemeral session (no shared cookies or cache), 20 s request / 60 s resource
  timeouts, at most 2 connections per host.
- A 50 MB cap is applied to both the declared and the actual size. The
  `Content-Type` must be `image/*` and map to an allowlisted extension; the
  filename never comes from the caller-supplied URL.
- `ImageContentValidator` re-checks magic bytes with `CGImageSource` before
  anything is copied into managed storage. `PhotoStorage`, the recovery journal
  and `LibraryBackupService` additionally reject path traversal, absolute paths
  and symlinks.
- Downloads are staged in the app's own Caches container (`0700`), not the
  shared system temporary directory, and are removed by the owning import
  session.

### Cross-process entry points

| Channel | Registered by | Effect |
| ------- | ------------- | ------ |
| `imagegallery://open?photoId=` | `CFBundleURLTypes` | selects a photo |
| `imagegallery://web-import?...` | `CFBundleURLTypes` | **confirmation prompt only** |
| AppleScript (`.sdef`, 7 commands) | `NSAppleScriptEnabled` | import / search / create folder / add tag / set rating |
| Safari Web Extension | `com.apple.Safari.web-extension` | sends `imageURL` / `pageURL` / optional `batchId` to the host app |
| Chromium native messaging host | browser-started stdio process | same three keys, same policy; only opens `imagegallery://web-import` |

The URL scheme and the extension are **not cryptographically authenticated**:
the two binaries now compile the same host-policy source, but they have no
shared App Group or secret, and any local process can construct the same URL.
This is why `web-import` never executes
directly — `AppDelegate` posts a pending request, and the main window shows the
source host and requires an explicit **Download and Import** click before any
network request or library write occurs. User confirmation is the trust
boundary. The scheme parser also rejects unknown keys, duplicate keys and
oversized values.

Apple Events are mediated by macOS TCC automation prompts; the app does not
verify the sender's code signature. Treat AppleScript automation as a local,
user-authorized channel.

### What this means in practice

- An attacker who can already execute code as the user has the same access as
  the user — sandbox + TCC limits apply as normal.
- A remote web page cannot silently add photos or probe the network: it needs
  an explicit user action in the browser (right-click, or toolbar click plus
  per-image selection) **and** one confirmation in the app, and every
  destination must pass the host policy. A `batchId` only groups URLs for a
  single prompt; it grants no additional authority.
- There is no network listener and no custom XPC service. The Safari extension
  uses Safari's standard native messaging and LaunchServices URL delivery.
  The in-page picker reads the DOM only (including open shadow roots and
  same-origin frames), never calls `fetch`, and never injects into subframes;
  every candidate URL is rechecked by the background script and again by the
  native host policy before any download is considered.
- The Chromium native messaging host adds a process, not a capability. It reads
  length-prefixed frames from stdin, applies the same host policy and key
  allow-list as the Safari handler, and calls `NSWorkspace.open` on the
  reconstructed route. It contains no download code, opens no port, and holds no
  secret, so invoking it by hand grants nothing beyond `open imagegallery://…`,
  which any local process can already do. Chromium only starts it for the
  extension origins listed in `allowed_origins`; the host likewise rejects
  unknown keys before touching LaunchServices.
- A malicious image file remains the main file-parser attack surface; report
  any path that bypasses `ImageContentValidator`.

### Residual risks (accepted, tracked)

- **DNS rebinding / hostname → private IP**: host validation is string based.
  A public hostname that resolves to a private address at connection time is
  not detected. Full mitigation requires `getaddrinfo` validation at connect
  time.
- **Blind SSRF via redirect fallback**: if an OS version bypasses the redirect
  delegate, an intermediate hop could be contacted before the final URL is
  rejected. No response body or error detail is returned to the requester.
- **Download-then-check size**: `URLSession.download` writes the body before the
  actual-size check; the resource timeout and 50 MB cap bound the exposure.
- **AppleScript path scope**: the `import` command accepts any POSIX path and
  recursively enumerates directories, bounded by the app sandbox and TCC.
- **No token between extension and host**: confirmation is UI-based, not
  cryptographic.
- Formal signing/notarization, Gatekeeper validation and backup-restore entry
  authorization are covered by `HANDOFF.md` (NP-805) and `ARCHITECTURE.md`.

## Data handling

| Data class      | Storage                                    | Encryption at rest |
| --------------- | ------------------------------------------ | ------------------ |
| Photo files     | `~/Library/Application Support/ImageGallery/Photos/` | FileVault only     |
| SwiftData store | Same dir, `store.sqlite` (+ WAL/SHM)       | FileVault only     |
| User settings   | `~/Library/Preferences/com.imagegallery.ImageGallery.plist` | FileVault only |
| Crash logs      | `~/Library/Logs/ImageGallery/`             | FileVault only     |
| Recent imports  | `~/Library/Preferences/...RecentPhotos`    | FileVault only     |
| Web import staging | App container `Caches/ImageGalleryWebImports/`, `0700` | FileVault only |

ImageGallery does not provide application-level encryption. Users wanting
at-rest encryption for photo files should enable FileVault on the macOS
volume (Apple's full-disk encryption).

## Hardening checklist (for contributors)

When adding a new code path that touches:

- **Files imported from user** → validate file extension, check magic bytes
  with `CGImageSourceCreateWithURL`, never use `try!` on the read
- **Network** → only `WebImageDownloadService` may call `URLSession`. Host and
  redirect rules live in `Shared/RemoteImageHostPolicy.swift`, which is compiled
  into the app, the Safari extension and the Chromium native messaging host;
  change it once and all three processes update together. The Chromium host must
  stay free of download code — it only rebuilds and opens the `web-import`
  route. Never remove or bypass the web-import confirmation prompt.
- **URL scheme / AppleScript** → reject unknown, duplicate and oversized
  parameters; do not add destructive commands to the externally reachable
  command enum
- **Sandbox entitlements** → never request more capabilities than necessary;
  read the existing `ImageGallery.entitlements` before adding
- **Logging** → use `Logger.<subsystem>.<level>`, never `print` or `NSLog`
  with PII (filenames are OK; geotags, IP addresses, anything user-identifying
  must be `privacy: .private`)

## Acknowledgements

We follow [coordinated disclosure](https://en.wikipedia.org/wiki/Coordinated_vulnerability_disclosure)
and credit reporters in the CHANGELOG (with permission) once a fix is
shipped.
