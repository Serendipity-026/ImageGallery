# Security Policy

## Supported versions

| Version | Supported          |
| ------- | ------------------ |
| 1.0.x   | ✅ Active          |
| < 1.0   | ❌ Pre-release     |

## Reporting a vulnerability

**Please do NOT open a public issue for security problems.**

Email: `security@imagegallery.local` (placeholder — replace before public release).

When reporting, please include:

1. **Summary** — one-sentence description of the vulnerability
2. **Impact** — what an attacker could achieve (data exfiltration, RCE, DoS, etc.)
3. **Reproduction** — minimal steps to trigger, including macOS version + app build
4. **Affected versions** — which builds you tested against
5. **Disclosure timeline** — your preferred coordinated disclosure window (default: 90 days)

We will acknowledge receipt within 3 business days and provide a remediation plan
within 14 days for confirmed vulnerabilities.

## Security model

ImageGallery is a **single-user, local-only** application. The threat model is
deliberately narrow:

- **No network code** — the app makes zero outbound HTTP requests. There is no
  telemetry, no analytics, no auto-update, no cloud sync.
- **Sandboxed by default** — runs in the macOS app sandbox, granted
  user-selected file access only. Cannot read arbitrary disk locations.
- **No third-party dependencies** — zero Swift packages, zero runtime dylibs.
  Reduces supply-chain attack surface.
- **Crash logs are local** — `CrashReporter` writes to
  `~/Library/Logs/ImageGallery/` and never leaves the device. No remote upload.

### What this means in practice

- An attacker who can already execute code as the user has the same access as
  the user — sandbox + TCC limits apply as normal.
- An attacker who *cannot* execute code as the user has **no attack surface**
  through ImageGallery — there is no network listener, no IPC, no XPC service.
- A vulnerability in `CrashReporter` or `ImageImporter` could only be reached
  by feeding the app a malicious file (image / photo bundle). These paths
  validate file types and use `try`/`do`/`catch` throughout; report any path
  that bypasses validation.

## Data handling

| Data class      | Storage                                    | Encryption at rest |
| --------------- | ------------------------------------------ | ------------------ |
| Photo files     | `~/Library/Application Support/ImageGallery/Photos/` | FileVault only     |
| SwiftData store | Same dir, `store.sqlite` (+ WAL/SHM)       | FileVault only     |
| User settings   | `~/Library/Preferences/com.imagegallery.ImageGallery.plist` | FileVault only |
| Crash logs      | `~/Library/Logs/ImageGallery/`             | FileVault only     |
| Recent imports  | `~/Library/Preferences/...RecentPhotos`    | FileVault only     |

ImageGallery does not provide application-level encryption. Users wanting
at-rest encryption for photo files should enable FileVault on the macOS
volume (Apple's full-disk encryption).

## Hardening checklist (for contributors)

When adding a new code path that touches:

- **Files imported from user** → validate file extension, check magic bytes
  with `CGImageSourceCreateWithURL`, never use `try!` on the read
- **Network** → there should be no network code. If you think you need it,
  discuss first (project policy)
- **Sandbox entitlements** → never request more capabilities than necessary;
  read the existing `ImageGallery.entitlements` before adding
- **Logging** → use `Logger.<subsystem>.<level>`, never `print` or `NSLog`
  with PII (filenames are OK; geotags, IP addresses, anything user-identifying
  must be `privacy: .private`)

## Acknowledgements

We follow [coordinated disclosure](https://en.wikipedia.org/wiki/Coordinated_vulnerability_disclosure)
and credit reporters in the CHANGELOG (with permission) once a fix is
shipped.
