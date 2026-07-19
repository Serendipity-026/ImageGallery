# Phase 7 Large-Library Fixture Protocol

## Purpose

NP-701 provides repeatable 10k and 50k libraries for Release profiling. The
fixture contains no user or downloaded content. It is generated entirely from a
fixed seed and stored outside the normal ImageGallery library.

## Safety boundary

- Generation requires `IMAGEGALLERY_PERFORMANCE_FIXTURE=1`.
- The store root must be one UUID child of the app container's
  `Application Support/ImageGallery/PerformanceRuns` directory.
- The defaults suite must start with
  `com.iridescent.ImageGallery.Performance.`.
- The app rejects unsupported sizes; only 10,000 and 50,000 are accepted.
- The preparation script deletes only its validated performance-run child. It
  never reads, moves, imports, or deletes the default library.

## Dataset contract

Each profile is generated with schema version 1 and seed 701 by default:

- 32 albums and 24 tags;
- deterministic UUIDs, filenames, dates, ratings, notes, relationships and
  hashes;
- 1% of photos in Recently Deleted;
- deterministic favorite, unfiled, tagged and duplicate distributions;
- 12 generated 1920×1080 JPEG variants;
- one unique file path per photo, backed by hard links to the generated JPEGs;
- folders sharded in groups of 1,000 files to keep directory operations bounded.

`manifest.json` records the configuration, distribution counts and a SHA-256
digest of the logical dataset. The absolute root is deliberately excluded from
the digest, so regenerating the same size and seed must produce the same digest.

## Generate

```bash
./scripts/prepare-phase7-library.sh 10000
./scripts/prepare-phase7-library.sh 50000
```

An optional second argument changes the seed. Phase 7 release baselines use seed
701 unless the source-of-truth plan records a deliberate version change.

The script builds the Release app, recreates only the selected isolated run,
generates the SwiftData store and source files, then prints the manifest.

## Profile launch contract

Use the same environment flag, storage root and defaults suite without
`-performance-fixture-action prepare`. The Release app then opens the prepared
store normally and runs the production window, query, thumbnail and file-monitor
paths against that isolated dataset.

Trace summaries must record:

- fixture profile ID and logical digest;
- machine, macOS and build configuration;
- cold/warm state;
- exact interaction and duration;
- Time Profiler, Points of Interest, SwiftUI and memory observations.
