//
//  ImageImporter+Dedup.swift
//  ImageGallery
//
//  ImageImporter duplicate detection.
//  Uses existing Photo.fileHash values plus SHA256 hashes for incoming URLs to
//  identify files already present in the library. Hashing itself lives in
//  ImageImporter+Collect.swift so duplicate checks and imports share one loop.
//
//  Related symbols:
//    - ImageImporter (main file) — dedup is an ImageImporter member method
//    - Photo @Model (SwiftData) — fileHash field
//    - ModelContext (ImageImporter.modelContext) — fetches existing photos
//    - CryptoKit.SHA256 (Foundation) — hashes incoming URLs
//    - importURLs — calls dedup
//    - ContentViewModel.startImport (Models/ViewModel) — uses the result to decide the confirmation dialog
//

import Foundation
import SwiftData

extension ImageImporter {
    // MARK: - Duplicate Detection

    /// Duplicate check result.
    /// Scans existing photos' fileHash values and hashes incoming URLs, returning
    /// the source URLs that already exist in the library.
    struct DuplicateCheckResult: Sendable {
        let existing: [URL]  // Source URLs already present (matching fileHash)
        let newCount: Int  // Truly new files
        let totalCount: Int  // Total count

        var hasDuplicates: Bool { !existing.isEmpty }
    }

    /// Async duplicate check that runs SHA256 on a background actor without blocking the main thread.
    /// - Progress callback onProgress(current, total) — called once per hashed file
    /// - onProgress runs in a @MainActor context (the content view awaits and the closure hops to MainActor)
    static func checkDuplicatesAsync(
        newURLs: [URL],
        in modelContext: ModelContext,
        onProgress: @MainActor @Sendable @escaping (Int, Int) -> Void = { _, _ in }
    ) async -> DuplicateCheckResult {
        // 1. Fetch existing fileHash values on the main thread first (SwiftData restriction).
        // Fetch only the fileHash column so Photo objects and unrelated fields stay out of memory.
        var existingFetch = FetchDescriptor<Photo>(predicate: #Predicate { $0.fileHash != nil })
        existingFetch.propertiesToFetch = [\Photo.fileHash]
        let existingPhotos = (try? modelContext.fetch(existingFetch)) ?? []
        let existingHashesSet: Set<String> = Set(existingPhotos.compactMap { $0.fileHash })

        // 2. Hash incoming URLs on a background actor without blocking the main thread.
        let total = newURLs.count
        var existing: [URL] = []
        var newCount = 0
        for outerBatch in Self.hashBatches(for: newURLs.count) {
            if Task.isCancelled { break }
            let batchResults = await Self.hashBatch(newURLs: newURLs, outerBatch: outerBatch)
            // TaskGroup completion order is not guaranteed; sort by index before reporting progress.
            for (index, url, hash) in batchResults.sorted(by: { $0.0 < $1.0 }) {
                guard let url = url else { continue }
                if let hash = hash, existingHashesSet.contains(hash) {
                    existing.append(url)
                } else {
                    newCount += 1
                }
                // onProgress is a synchronous @MainActor closure.
                onProgress(index + 1, total)
            }
        }

        return DuplicateCheckResult(
            existing: existing,
            newCount: newCount,
            totalCount: total
        )
    }

    /// Adds tasks in batches and drains each batch to bound concurrent IO and file descriptors.
    /// Inner batches hold 8 files, 3 outer batches run concurrently, capping total concurrency at 24.
    private static func hashBatches(for count: Int) -> [[[Int]]] {
        let batchSize = 8
        let innerBatches = stride(from: 0, to: count, by: batchSize).map { start -> [Int] in
            let end = min(start + batchSize, count)
            return Array(start..<end)
        }
        return stride(from: 0, to: innerBatches.count, by: 3).map { start -> [[Int]] in
            let end = min(start + 3, innerBatches.count)
            return Array(innerBatches[start..<end])
        }
    }

    private static func hashBatch(
        newURLs: [URL],
        outerBatch: [[Int]]
    ) async -> [(Int, URL?, String?)] {
        let units = outerBatch.flatMap { $0 }.map { ($0, newURLs[$0]) }
        return await withTaskGroup(of: (Int, URL?, String?).self) { group in
            for (index, url) in units {
                group.addTask(priority: .userInitiated) {
                    let hash = Self.fileHash(at: url)
                    return (index, url, hash)
                }
            }
            var results: [(Int, URL?, String?)] = []
            for await result in group {
                results.append(result)
            }
            return results
        }
    }
}
