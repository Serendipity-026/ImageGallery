//
//  ImageImporter.swift
//  ImageGallery
//
//  V6.142 (ImageImporter 拆分): @MainActor struct 1 file 拆 5 file
//    V6.142.1 → +Types.swift (ImportProgress + ImportResult 2 type, 48 行)
//    V6.142.2 → +Dedup.swift (V3.6.24 重复检测段, 117 行)
//    V6.142.3 → +Import.swift (V6.95.0 importURLs 主导入函数, 160 行)
//    V6.142.4 → +Collect.swift (2 collectFiles + V6.95.0 computeFileHashAsync, 80 行)
//    V6.142.4 → 主 file 收口 — 头注释 + 关联字段
//
//  V3.6.24: 重复检测 (SHA256 fileHash)
//  V5.13: 返回 ImportResult, 注入 PhotoStorage 便于测试
//  V5.15: 进度回调 4 参数 (current, total, inserted, failureCount)
//  V6.09: 防 symlink 循环 visited Set
//  V6.22.5: 替 8 个 print → Logger.importer
//  V6.95.0: 改 async — 之前同步, SHA256 大文件 (RAW 50MB+) 卡主线程 100ms-1s
//    整个 importURLs 走 MainActor (modelContext 限制), 但 SHA256 计算卸到 background
//  V6.62 (P4.4): 删 V3.6.27 同步 dedup 版本 (37 LOC dead code)
//
//  范式 (跟 V6.119-141 一致): struct 跨 file extension 抽业务 func 段
//    - stored property (@MainActor 标记) 不能跨 file extension
//    - 业务 func 可以跨 file extension 抽
//
//  主 file 现在: ImageImporter struct 头 (5 stored property + @MainActor 标记)
//    4 业务 func 段 (dedup + importURLs + 2 collectFiles + computeFileHashAsync) 抽 4 file
//
//  关联字段:
//    - 2 type (ImageImporter+Types.swift) — ImportProgress + ImportResult
//    - 1 dedup func 段 (ImageImporter+Dedup.swift) — V3.6.24 重复检测
//    - 1 import func 段 (ImageImporter+Import.swift) — V6.95.0 主导入函数
//    - 3 helper func 段 (ImageImporter+Collect.swift) — 2 collectFiles + computeFileHashAsync
//    - Photo @Model (SwiftData) — insert / fetch
//    - PhotoStorage (storage stored property) — 注入便于测试
//    - ModelContext (modelContext stored property) — SwiftData save
//

import Foundation
import ImageIO
import CryptoKit
import SwiftData
import os  // V6.22.5: 替 8 个 print, 用 Logger.importer

/// V6.95.0: 标 @MainActor — importURLs 改 async 后, modelContext 操作必须仍在主 actor
@MainActor
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 ModelContext + Folder (@Model), SwiftData @Model 非 Sendable, 用 @unchecked escape hatch (V6.181 范式)
struct ImageImporter: @unchecked Sendable {
    let modelContext: ModelContext
    /// 导入时自动归入的目标文件夹（nil = 不归类）
    let folder: Folder?
    /// V5.15: 进度回调签名 (current, total, inserted, failureCount)
    ///   current/total 跟踪文件索引（incl. unsupported skip）
    ///   inserted/failureCount 跟踪结果数——UI 显示更准
    var onProgress: ((Int, Int, Int, Int, URL?) -> Void)? = nil

     let supportedExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "gif", "bmp", "webp"
    ]

    /// V5.13: 注入 PhotoStorage 便于测试（默认 .shared 向后兼容）
    var storage: PhotoStorage = .shared
}
