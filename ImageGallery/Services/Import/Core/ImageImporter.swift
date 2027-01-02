//
//  ImageImporter.swift
//  ImageGallery
//
//  ImageImporter core state.
//  Import behavior is split into focused extension files for duplicate checks,
//  file collection, and the two-phase import pipeline.
//
//  Related symbols:
//    - ImageImporter+Types.swift — ImportProgress + ImportResult
//    - ImageImporter+Dedup.swift — duplicate detection
//    - ImageImporter+Import.swift — main import entry point
//    - ImageImporter+Collect.swift — file collection + hash helpers
//    - Photo @Model (SwiftData) — insert / fetch
//    - PhotoStorage (storage stored property) — injected for tests
//    - ModelContext (modelContext stored property) — SwiftData save
//

import CryptoKit
import Foundation
import ImageIO
import SwiftData
import os

/// modelContext operations must stay on the main actor.
@MainActor
// swift6-mode-scan: ignore unchecked_sendable_misuse Contains ModelContext + Folder (@Model); SwiftData @Model is not Sendable.
// Sync discipline: @MainActor struct; ModelContext, Folder and progress callbacks are touched only on the main actor.
struct ImageImporter: @unchecked Sendable {
    let modelContext: ModelContext
    /// Target folder that imported photos are filed into automatically (nil = no filing).
    let folder: Folder?
    /// Import metadata policy captured from UserSettings when the operation starts.
    var readsEXIF: Bool = true
    var preferredTimeSource: DefaultTimeSource = .defaultValue
    var webSources: [URL: WebImageImportRequest] = [:]

    /// Progress callback signature (current, total, inserted, failureCount, currentURL).
    /// current/total track file indices (including unsupported skips); inserted/failureCount track result counts.
    var onProgress: ((Int, Int, Int, Int, URL?) -> Void)? = nil

    // The extension sets live in Domain so import, relinking and photo
    // predicates share one source; these aliases keep existing call sites.
    nonisolated static let supportedRAWExtensions = SupportedFileExtensions.rawImages
    nonisolated static let supportedImageExtensions = SupportedFileExtensions.images
    nonisolated static let supportedMediaExtensions = SupportedFileExtensions.media
    nonisolated static let supportedFileExtensions = SupportedFileExtensions.all
    let supportedExtensions = Self.supportedFileExtensions

    /// Injected storage keeps imports scoped to the owning library.
    var storage: PhotoStorage

    init(
        modelContext: ModelContext,
        folder: Folder?,
        readsEXIF: Bool = true,
        preferredTimeSource: DefaultTimeSource = .defaultValue,
        storage: PhotoStorage = .shared,
        onProgress: ((Int, Int, Int, Int, URL?) -> Void)? = nil
    ) {
        self.modelContext = modelContext
        self.folder = folder
        self.readsEXIF = readsEXIF
        self.preferredTimeSource = preferredTimeSource
        self.storage = storage
        self.onProgress = onProgress
    }
}
