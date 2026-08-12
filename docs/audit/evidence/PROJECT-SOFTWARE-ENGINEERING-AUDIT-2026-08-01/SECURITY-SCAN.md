# Security Review: ImageGallery

## Scope

The scan reviewed the canonical include paths and exclusions listed below.

- Scan mode: repository
- Target kind: git_revision
- Target ID: target_sha256_f7d63c7cf832e2f322497b2364351149324bfee9ab96d5f00b8e778318e191d3
- Revision: 36849d2012130bf70aabdac8f18afe03808e2131
- Inventory strategy: repository
- Included paths: .
- Excluded paths: none
- Runtime or test status: not recorded

### Scan Summary

| Field | Value |
| --- | --- |
| Reportable findings | 12 |
| Severity mix | high: 2, medium: 4, low: 6 |
| Confidence mix | high: 11, medium: 1 |
| Coverage | partial |
| Validation mode | not recorded |

Canonical artifacts: `scan-manifest.json`, `findings.json`, and `coverage.json`. This report is a deterministic projection of those files.

## Threat Model

No explicit canonical threat-model summary was recorded.

## Findings

| Finding | Severity | Confidence | Detailed write-up |
| --- | --- | --- | --- |
| [The dry_run dispatch input can inject shell commands into notarization](#finding-1) | high | high | inline below |
| [Crafted release tags can inject shell commands into a secret-bearing job](#finding-2) | high | high | inline below |
| [A mutable third-party action receives release-write authority](#finding-3) | medium | high | inline below |
| [Rename recovery accepts sibling paths outside managed storage](#finding-4) | medium | high | inline below |
| [Deletion recovery trusts an unconfined journal destination](#finding-5) | medium | high | inline below |
| [Permanent deletion trusts restored photo paths outside managed storage](#finding-6) | medium | high | inline below |
| [Image imports persist files that ImageIO cannot decode](#finding-7) | low | high | inline below |
| [Performance scripts write predictable files in shared temporary storage](#finding-8) | low | high | inline below |
| [Unified logs publish user paths, queries, and crash text](#finding-9) | low | high | inline below |
| [Release signing disables library validation without a demonstrated need](#finding-10) | low | medium | inline below |
| [Missing-original relinking accepts arbitrary file contents](#finding-11) | low | high | inline below |
| [Backup verification has no manifest or workload limits](#finding-12) | low | high | inline below |

### Confidence Scale

| Label | Meaning |
| --- | --- |
| high | Direct evidence supports the finding with no material unresolved blocker. |
| medium | Evidence supports a plausible issue, but material runtime or reachability proof remains. |
| low | Evidence is incomplete and the item is retained only for explicit follow-up. |

<a id="finding-1"></a>

### [1] The dry_run dispatch input can inject shell commands into notarization

| Field | Value |
| --- | --- |
| Severity | high |
| Confidence | high |
| Confidence rationale | The unconstrained dispatch string is substituted into shell source in the same step that receives Apple notarization secrets. |
| Category | command-injection |
| CWE | CWE-78 |
| Affected lines | .github/workflows/release.yml:17-22, .github/workflows/release.yml:136-149, .github/workflows/release.yml:141 |

#### Summary

The workflow_dispatch dry_run string is interpolated directly into a shell program in a step that holds Apple notarization credentials.

#### Validation

The unconstrained dispatch string is substituted into shell source in the same step that receives Apple notarization secrets. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- dry_run is declared as an unconstrained workflow_dispatch string, then `${{ github.event.inputs.dry_run }}` is substituted inside the run script rather than passed through an environment variable. A caller allowed to dispatch the release workflow can supply shell syntax that is parsed by the runner. The same step exposes APPLE_TEAM_ID, APPLE_ID, and APPLE_ID_PASSWORD, so injected commands can use or transform those secrets before the intended notarytool invocation.

#### Dataflow

The canonical finding records the affected path at .github/workflows/release.yml:17-22, .github/workflows/release.yml:136-149, .github/workflows/release.yml:141, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**High** — The unconstrained dispatch string is substituted into shell source in the same step that receives Apple notarization secrets.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Make dry_run a boolean choice, pass it through env, compare exact accepted values in shell, and keep secrets out of steps that do not require them.

<a id="finding-2"></a>

### [2] Crafted release tags can inject shell commands into a secret-bearing job

| Field | Value |
| --- | --- |
| Severity | high |
| Confidence | high |
| Confidence rationale | Static tracing reaches a secret-bearing shell step, and git check-ref-format accepted both command-substitution tag forms. |
| Category | command-injection |
| CWE | CWE-78 |
| Affected lines | .github/workflows/release.yml:13-16, .github/workflows/release.yml:145, .github/workflows/release.yml:145-150, .github/workflows/release.yml:127 |

#### Summary

A pushed tag name is interpolated directly into release shell commands, allowing shell substitution in a credential-bearing release job.

#### Validation

Static tracing reaches a secret-bearing shell step, and git check-ref-format accepted both command-substitution tag forms. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- The release job triggers for every tag matching v\*. github.ref_name is embedded by GitHub into multiple run scripts, including the notarization step. Git permits tag refs such as `refs/tags/v$(id)` and backtick forms; after workflow expression substitution those tokens are shell syntax even though the surrounding filename is double-quoted. The notarization step holds APPLE_ID_PASSWORD and related credentials, so a collaborator able to push a crafted tag can execute commands in that context without modifying the workflow file.

#### Dataflow

The canonical finding records the affected path at .github/workflows/release.yml:13-16, .github/workflows/release.yml:145, .github/workflows/release.yml:145-150, .github/workflows/release.yml:127, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**High** — Static tracing reaches a secret-bearing shell step, and git check-ref-format accepted both command-substitution tag forms.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Pass github.ref_name through an environment variable, validate it against a strict release-version grammar, and use the validated value only as quoted data.

<a id="finding-3"></a>

### [3] A mutable third-party action receives release-write authority

| Field | Value |
| --- | --- |
| Severity | medium |
| Confidence | high |
| Confidence rationale | The workflow grants contents write and executes a third-party action selected by a mutable major tag. |
| Category | supply-chain |
| CWE | CWE-829 |
| Affected lines | .github/workflows/release.yml:152-162, .github/workflows/release.yml:154, .github/workflows/release.yml:24-25 |

#### Summary

The third-party GitHub Release action is referenced by a mutable major-version tag while receiving a contents-write token.

#### Validation

The workflow grants contents write and executes a third-party action selected by a mutable major tag. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- The release job uses `softprops/action-gh-release@v2` rather than an immutable commit SHA and explicitly passes GITHUB_TOKEN under job-level contents: write permission. If the upstream tag or publisher account is compromised, substituted action code can publish or alter repository releases with this token.

#### Dataflow

The canonical finding records the affected path at .github/workflows/release.yml:152-162, .github/workflows/release.yml:154, .github/workflows/release.yml:24-25, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Medium** — The workflow grants contents write and executes a third-party action selected by a mutable major tag.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Pin the action to a reviewed full commit SHA and minimize the job token permissions and exposure duration.

<a id="finding-4"></a>

### [4] Rename recovery accepts sibling paths outside managed storage

| Field | Value |
| --- | --- |
| Severity | medium |
| Confidence | high |
| Confidence rationale | The startup path accepts decoded journal paths after only a sibling-directory comparison. |
| Category | path-traversal |
| CWE | CWE-22, CWE-73 |
| Affected lines | ImageGallery/App/StartupMaintenanceService.swift:45-48, ImageGallery/Services/FileOperationRecoveryJournal.swift:116-127, ImageGallery/Services/FileOperationRecoveryJournal.swift:219-227, ImageGallery/Services/FileOperationRecoveryJournal.swift:143-164 |

#### Summary

Startup rename recovery accepts arbitrary same-directory paths from a restored journal.

#### Validation

The startup path accepts decoded journal paths after only a sibling-directory comparison. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- Startup decodes every JSON journal under the restored FileOperations directory. The only rename path guard checks that source and destination are siblings; it does not require either path to be below PhotoStorage.photosDirectory. If the restored Photo record matches the attacker-authored source path and only the destination exists, recovery moves destination to source automatically during launch.

#### Dataflow

The canonical finding records the affected path at ImageGallery/App/StartupMaintenanceService.swift:45-48, ImageGallery/Services/FileOperationRecoveryJournal.swift:116-127, ImageGallery/Services/FileOperationRecoveryJournal.swift:219-227, ImageGallery/Services/FileOperationRecoveryJournal.swift:143-164, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Medium** — The startup path accepts decoded journal paths after only a sibling-directory comparison.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Require both canonical rename paths to remain under the managed Photos root, reject symbolic-link components, and quarantine invalid restored journals.

<a id="finding-5"></a>

### [5] Deletion recovery trusts an unconfined journal destination

| Field | Value |
| --- | --- |
| Severity | medium |
| Confidence | high |
| Confidence rationale | Decoded journal data controls the restore destination; only the staged source is confined to PendingDeletion. |
| Category | path-traversal |
| CWE | CWE-22, CWE-73 |
| Affected lines | ImageGallery/App/StartupMaintenanceService.swift:45-48, ImageGallery/Services/FileOperationRecoveryJournal.swift:116-127, ImageGallery/Services/FileOperationRecoveryJournal.swift:172-200, ImageGallery/Services/PhotoStorage.swift:125-127 |

#### Summary

Startup deletion recovery constrains the staged path but not the restored destination path.

#### Validation

Decoded journal data controls the restore destination; only the staged source is confined to PendingDeletion. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- Permanent-deletion recovery verifies only that stagedURL is directly under PendingDeletion. originalURL comes from decoded journal data and is compared with a restored Photo record, but is never required to be under Photos. When the staged file exists and the attacker-chosen original path does not, startup moves the staged payload to that arbitrary app-accessible path.

#### Dataflow

The canonical finding records the affected path at ImageGallery/App/StartupMaintenanceService.swift:45-48, ImageGallery/Services/FileOperationRecoveryJournal.swift:116-127, ImageGallery/Services/FileOperationRecoveryJournal.swift:172-200, ImageGallery/Services/PhotoStorage.swift:125-127, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Medium** — Decoded journal data controls the restore destination; only the staged source is confined to PendingDeletion.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Canonicalize every journal path and require staged paths under PendingDeletion and original destinations under the managed Photos root before performing recovery.

<a id="finding-6"></a>

### [6] Permanent deletion trusts restored photo paths outside managed storage

| Field | Value |
| --- | --- |
| Severity | medium |
| Confidence | high |
| Confidence rationale | The destructive transaction uses restored Photo.fileURL directly and PhotoStorage performs no managed-root containment check. |
| Category | path-traversal |
| CWE | CWE-22, CWE-73 |
| Affected lines | ImageGallery/Services/LibraryRestoreCoordinator.swift:36-66, ImageGallery/Services/RecycleBinService.swift:130-159, ImageGallery/Services/PhotoStorage.swift:115-130 |

#### Summary

Permanent deletion trusts restored Photo.fileURL values without requiring managed-library containment.

#### Validation

The destructive transaction uses restored Photo.fileURL directly and PhotoStorage performs no managed-root containment check. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- A restored SwiftData store can supply Photo.fileURL. purgeAll creates staging entries directly from each stored URL and PhotoStorage moves that source into PendingDeletion, then removes the staged file after the database save. Neither RecycleBinService nor PhotoStorage requires the original URL to be a regular file directly under photosDirectory. A crafted backup can therefore point a trashed Photo at another app-accessible file and cause empty-trash or retention purge to move and delete it.

#### Dataflow

The canonical finding records the affected path at ImageGallery/Services/LibraryRestoreCoordinator.swift:36-66, ImageGallery/Services/RecycleBinService.swift:130-159, ImageGallery/Services/PhotoStorage.swift:115-130, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Medium** — The destructive transaction uses restored Photo.fileURL directly and PhotoStorage performs no managed-root containment check.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Centralize a no-symlink managed-file invariant in PhotoStorage and refuse destructive operations unless the canonical source is a regular file directly under the managed Photos root.

<a id="finding-7"></a>

### [7] Image imports persist files that ImageIO cannot decode

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | high |
| Confidence rationale | A direct source trace shows ImageIO rejection is logged but does not stop insertion. |
| Category | input-validation |
| CWE | CWE-20 |
| Affected lines | ImageGallery/Features/Import/Core/ImageImporter+Collect.swift:26-45, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:101-103, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:247-286, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:122-132 |

#### Summary

Files with an allowed extension remain importable even when ImageIO rejects their contents.

#### Validation

A direct source trace shows ImageIO rejection is logged but does not stop insertion. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- Collection and preparation accept files by path extension. CGImageSourceCreateWithURL failure only logs and leaves dimensions at zero; the copied file is still hashed, inserted as a Photo, and committed. A renamed non-image or malformed image therefore crosses the managed-library trust boundary without the magic-byte/ImageIO acceptance gate required by SECURITY.md, and is later offered repeatedly to ImageIO preview/metadata paths.

#### Dataflow

The canonical finding records the affected path at ImageGallery/Features/Import/Core/ImageImporter+Collect.swift:26-45, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:101-103, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:247-286, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:122-132, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — A direct source trace shows ImageIO rejection is logged but does not stop insertion.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Create one ImageIO-backed content validator and reject unsupported or undecodable inputs before copying, hashing, metadata work, or SwiftData insertion.

<a id="finding-8"></a>

### [8] Performance scripts write predictable files in shared temporary storage

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | high |
| Confidence rationale | The developer scripts use deterministic shared-temporary paths and redirections without an owner-private directory or no-follow check. |
| Category | insecure-temporary-file |
| CWE | CWE-59 |
| Affected lines | scripts/record-phase7-interaction.sh:40, scripts/record-phase7-launch.sh:27, scripts/record-phase7-memory.sh:35, scripts/record-phase7-interaction.sh:78, scripts/record-phase7-launch.sh:63, scripts/record-phase7-memory.sh:73 |

#### Summary

Phase 7 recording scripts write predictable files under the shared /private/tmp namespace without preventing symbolic-link substitution.

#### Validation

The developer scripts use deterministic shared-temporary paths and redirections without an owner-private directory or no-follow check. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- The scripts derive fixed trace/log names from allowlisted count and scenario values and then redirect app output or ask xctrace to open those paths. They do not create a caller-owned 0700 temporary directory, use an exclusive no-follow open, or verify the target is a regular file owned by the caller. Another local account can pre-create a matching symlink in /private/tmp so a developer running the script truncates or overwrites an arbitrary file writable by that developer.

#### Dataflow

The canonical finding records the affected path at scripts/record-phase7-interaction.sh:40, scripts/record-phase7-launch.sh:27, scripts/record-phase7-memory.sh:35, scripts/record-phase7-interaction.sh:78, scripts/record-phase7-launch.sh:63, scripts/record-phase7-memory.sh:73, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — The developer scripts use deterministic shared-temporary paths and redirections without an owner-private directory or no-follow check.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Create an owner-only temporary directory with mktemp -d, place all outputs below it, and validate regular-file ownership before reuse.

<a id="finding-9"></a>

### [9] Unified logs publish user paths, queries, and crash text

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | high |
| Confidence rationale | Multiple production log calls explicitly mark full paths, search terms and exception content public. |
| Category | sensitive-data-exposure |
| CWE | CWE-532 |
| Affected lines | ImageGallery/Features/Import/Core/ImageImporter+Import.swift:35-39, ImageGallery/Core/Cache/ImageLoader.swift:67-86, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:129-132, ImageGallery/Services/AppleScript/AppleScriptCommands+Search.swift:30-43, ImageGallery/Services/CrashReporter.swift:54-77, ImageGallery/Services/SecurityScopedBookmark.swift:29-42 |

#### Summary

Unified logging publishes full file paths, search text, and crash reasons as public data.

#### Validation

Multiple production log calls explicitly mark full paths, search terms and exception content public. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- Import and image-loading diagnostics mark complete source/destination paths public; bookmark creation logs the selected path public; AppleScript search logs the full query public; and CrashReporter mirrors the complete exception reason/body with %{public}@. These values can contain usernames, folder structure, personal search terms, or user-derived exception text and therefore bypass unified-log privacy redaction.

#### Dataflow

The canonical finding records the affected path at ImageGallery/Features/Import/Core/ImageImporter+Import.swift:35-39, ImageGallery/Core/Cache/ImageLoader.swift:67-86, ImageGallery/Features/Import/Core/ImageImporter+Import.swift:129-132, ImageGallery/Services/AppleScript/AppleScriptCommands+Search.swift:30-43, ImageGallery/Services/CrashReporter.swift:54-77, ImageGallery/Services/SecurityScopedBookmark.swift:29-42, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — Multiple production log calls explicitly mark full paths, search terms and exception content public.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Mark user-derived values private, log stable identifiers or basenames only where necessary, and keep full diagnostics in an explicit user-exported support bundle.

<a id="finding-10"></a>

### [10] Release signing disables library validation without a demonstrated need

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | medium |
| Confidence rationale | The signed target disables library validation while the reviewed runtime has no plugin or external unsigned-library requirement. |
| Category | platform-hardening |
| CWE | CWE-693 |
| Affected lines | ImageGallery/ImageGallery.entitlements:5-14, ImageGallery.xcodeproj/project.pbxproj:438-446 |

#### Summary

The shipped app disables hardened-runtime library validation for its entire process.

#### Validation

The signed target disables library validation while the reviewed runtime has no plugin or external unsigned-library requirement. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- The target enables the app sandbox and hardened runtime but also grants com.apple.security.cs.disable-library-validation. The entitlement comment attributes this to the built-in AppleScript dictionary and NSScriptCommand classes, which are compiled into the app and do not themselves require loading unsigned third-party libraries. No plugin system or external runtime framework boundary was found in the reviewed project configuration, so the entitlement removes a platform code-integrity control without a demonstrated runtime requirement.

#### Dataflow

The canonical finding records the affected path at ImageGallery/ImageGallery.entitlements:5-14, ImageGallery.xcodeproj/project.pbxproj:438-446, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — The signed target disables library validation while the reviewed runtime has no plugin or external unsigned-library requirement.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Remove the entitlement and run signed AppleScript, launch, update and notarization smoke tests; retain it only with a documented runtime dependency and compensating controls.

<a id="finding-11"></a>

### [11] Missing-original relinking accepts arbitrary file contents

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | high |
| Confidence rationale | The relink path copies and commits the selected file without invoking any image-content validator. |
| Category | input-validation |
| CWE | CWE-20 |
| Affected lines | ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:14-25, ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:22, ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:29-54, ImageGallery/Services/PhotoStorage.swift:71-85 |

#### Summary

Missing-original relinking copies and catalogs any selected file without verifying that its contents are an image.

#### Validation

The relink path copies and commits the selected file without invoking any image-content validator. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- The relink panel has no allowedContentTypes restriction, and the selected URL is copied directly into managed Photos storage before Photo.fileURL and Photo.filename are committed. This path does not call ImageIO, compare a detected type with an allowlist, or reject a failed decode. A renamed non-image or malformed image therefore enters the library through relinking even if the primary import path is later hardened.

#### Dataflow

The canonical finding records the affected path at ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:14-25, ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:22, ImageGallery/Presentation/ViewModels/Content/ContentViewModel+FileRelinking.swift:29-54, ImageGallery/Services/PhotoStorage.swift:71-85, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — The relink path copies and commits the selected file without invoking any image-content validator.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Apply the same ImageIO-backed allowlist used by import before a replacement is copied or committed, and restrict the open panel to supported image types.

<a id="finding-12"></a>

### [12] Backup verification has no manifest or workload limits

| Field | Value |
| --- | --- |
| Severity | low |
| Confidence | high |
| Confidence rationale | The verifier materializes and decodes the complete manifest and enumerates/hashes the complete payload without policy bounds. |
| Category | resource-exhaustion |
| CWE | CWE-400 |
| Affected lines | ImageGallery/Services/LibraryRestoreCoordinator.swift:22-25, ImageGallery/Services/LibraryBackupService.swift:136-170, ImageGallery/Services/LibraryBackupService.swift:214-224 |

#### Summary

Backup verification has no manifest or entry-count bounds before whole-file decoding and full-tree enumeration.

#### Validation

The verifier materializes and decodes the complete manifest and enumerates/hashes the complete payload without policy bounds. Validation details were not recorded separately.

Validation method: static source and configuration trace

Evidence:
- verifyPackage first materializes manifest.json with Data(contentsOf:) and decodes an unbounded files array, then recursively enumerates every payload file and hashes every listed entry. The format has no maximum manifest size, file count, total byte count, depth, or per-file size. A user-selected malicious backup can force excessive memory, filesystem traversal, and hashing before rejection.

#### Dataflow

The canonical finding records the affected path at ImageGallery/Services/LibraryRestoreCoordinator.swift:22-25, ImageGallery/Services/LibraryBackupService.swift:136-170, ImageGallery/Services/LibraryBackupService.swift:214-224, but no expanded source-to-sink narrative was recorded.

#### Reachability

Reachability was not recorded beyond the canonical finding summary and affected locations.

#### Severity

**Low** — The verifier materializes and decodes the complete manifest and enumerates/hashes the complete payload without policy bounds.

Raise severity if the boundary is remotely reachable or grants broader filesystem/secret access; lower it if a verified platform policy makes the sink unreachable.

#### Remediation

Enforce versioned limits for manifest bytes, entry count, total bytes, depth and per-file size before decoding or hashing, and stream large work off the main actor.

## Reviewed Surfaces

| Surface | Risk Area | Outcome | Notes |
| --- | --- | --- | --- |
| Import, relink, image decoding and bookmark ingress | untrusted local file ingestion | Reported | No additional canonical notes were recorded. Evidence: artifacts/03_coverage/coverage-a.md |
| Managed storage, trash, journals, backup and restore | destructive filesystem transactions and restored state | Reported | No additional canonical notes were recorded. Evidence: artifacts/03_coverage/coverage-b.md |
| Release automation, signing, sandbox, logs and developer scripts | credential boundary, code integrity and local privacy | Reported | No additional canonical notes were recorded. Evidence: artifacts/03_coverage/coverage-c.md |

## Open Questions And Follow Up

- Source proves missing filename containment, but a harmless test-signed sandbox experiment is required to establish whether the Powerbox grant permits a write outside the selected export directory.
  - Follow-up prompt: Review deferred unit candidate-c476844f49c089f6 and close its stated proof gap. Paths: ImageGallery/Presentation/ViewModels/Grid/Operations/GridViewModel+Sharing.swift. Surfaces: surface_storage_recovery_and_backup.
- Source proves symlink-following recursion, but a harmless test-signed sandbox experiment is required to establish access outside the selected folder root.
  - Follow-up prompt: Review deferred unit candidate-7bd8281bb82a754c and close its stated proof gap. Paths: ImageGallery/Features/Import/Core/ImageImporter+Collect.swift, ImageGallery/Presentation/ViewModels/Import/ImportViewModel+Selection.swift. Surfaces: surface_import_and_relink.
