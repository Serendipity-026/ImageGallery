//
//  ImageImporter.swift
//  ImageGallery
//
//  ImageImporter core state.
//  Import behavior is split into focused extension files for duplicate checks,
//  file collection, and the two-phase import pipeline.
//
//  关联字段:
//    - ImageImporter+Types.swift — ImportProgress + ImportResult
//    - ImageImporter+Dedup.swift — 重复检测
//    - ImageImporter+Import.swift — 主导入函数
//    - ImageImporter+Collect.swift — 文件收集 + hash helper
//    - Photo @Model (SwiftData) — insert / fetch
//    - PhotoStorage (storage stored property) — 注入便于测试
//    - ModelContext (modelContext stored property) — SwiftData save
//

import Foundation
import ImageIO
import CryptoKit
import SwiftData
import os

/// modelContext 操作必须保持在主 actor。
@MainActor
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 ModelContext + Folder (@Model), SwiftData @Model 非 Sendable。
// Sync discipline: @MainActor struct; ModelContext, Folder and progress callbacks are touched only on the main actor.
struct ImageImporter: @unchecked Sendable {
    let modelContext: ModelContext
    /// 导入时自动归入的目标文件夹（nil = 不归类）
    let folder: Folder?
    /// Import metadata policy captured from UserSettings when the operation starts.
    var readsEXIF: Bool = true
    var preferredTimeSource: DefaultTimeSource = .defaultValue
    var webSources: [URL: WebImageImportRequest] = [:]

    /// 进度回调签名 (current, total, inserted, failureCount, currentURL)。
    /// current/total 跟踪文件索引（包含 unsupported skip），inserted/failureCount 跟踪结果数。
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
