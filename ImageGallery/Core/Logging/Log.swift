//
//  Log.swift
//  ImageGallery
//
//  Centralized os.Logger subsystem and categories.
//
//  Categories:
//    - swiftData      SwiftData 持久化 (save / fetch 错误)
//    - imageIO        图片加载 (ImageLoader / ThumbnailCache)
//    - recycleBin     回收站操作 (RecycleBinService)
//    - importer       图片导入流程
//    - app            App 启动 / ModelContainer / 通知
//    - color          Tag 颜色调色板计算
//
//  使用: Logger.app.error("...") / Logger.color.debug("...")
//  Console.app 过滤: subsystem = Log.subsystem
//

import Foundation
import os

/// Shared logging subsystem.
enum Log {
    /// Single subsystem string aligned with PRODUCT_BUNDLE_IDENTIFIER.
    nonisolated static let subsystem = "com.iridescent.ImageGallery"
}

extension Logger {
    /// App startup, ModelContainer, and notifications.
    nonisolated static let app = Logger(subsystem: Log.subsystem, category: "app")

    /// SwiftData persistence and fetch diagnostics.
    nonisolated static let swiftData = Logger(subsystem: Log.subsystem, category: "swiftData")

    /// Image loading diagnostics.
    nonisolated static let imageIO = Logger(subsystem: Log.subsystem, category: "imageIO")

    /// Recycle bin operation diagnostics.
    nonisolated static let recycleBin = Logger(subsystem: Log.subsystem, category: "recycleBin")

    /// Image import flow diagnostics.
    nonisolated static let importer = Logger(subsystem: Log.subsystem, category: "importer")

    /// Persistent thumbnail-cache lifecycle and bounded maintenance events.
    nonisolated static let cache = Logger(subsystem: Log.subsystem, category: "cache")

    /// Tag color palette diagnostics.
    nonisolated static let color = Logger(subsystem: Log.subsystem, category: "color")
}
