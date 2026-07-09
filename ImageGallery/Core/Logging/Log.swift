//
//  Log.swift
//  ImageGallery
//
//  V6.95.1: Logger subsystem 集中化 (audit item C23)
//
//  之前: 7 个 Logger 散落在 3 个文件, subsystem 字符串不统一:
//    - ImageGalleryApp.swift: "com.imagegallery.app" (typo, 跟 PRODUCT_BUNDLE_IDENTIFIER 不符)
//    - SwiftDataLogging.swift: "com.iridescent.ImageGallery" (正确)
//    - Models/Tag.swift: "ImageGallery" (不完整, 跟标准格式不符)
//  现在: 单一真相源 Log.subsystem + 7 个标准化 category
//
//  分类 (按 V4.9.4 起的累积):
//    - swiftData      SwiftData 持久化 (save / fetch 错误)
//    - imageIO        图片加载 (ImageLoader / ThumbnailCache)
//    - recycleBin     回收站操作 (RecycleBinService)
//    - importer       图片导入流程 (V6.22.5)
//    - app            App 启动 / ModelContainer / 通知 (V6.95.1 新集中)
//    - color          Tag 颜色调色板计算 (V6.95.1 新集中)
//
//  使用: Logger.app.error("...") / Logger.color.debug("...")
//  Console.app 过滤: subsystem = Log.subsystem
//

import Foundation
import os

/// V6.95.1: Logger subsystem 集中化 (audit C23)
enum Log {
    /// 单一 subsystem 字符串 — 跟 PRODUCT_BUNDLE_IDENTIFIER 对齐
    ///   之前 ImageGalleryApp.swift 用 "com.imagegallery.app" (typo), Tag.swift 用 "ImageGallery" (不完整)
    ///   现在统一为 com.iridescent.ImageGallery (跟 SwiftDataLogging.swift 既有常量一致)
    nonisolated static let subsystem = "com.iridescent.ImageGallery"
}

extension Logger {
    /// V6.95.1: App 启动 / ModelContainer / 通知
    ///   取代 ImageGalleryApp.swift:265 的 ad-hoc Logger(subsystem: "com.imagegallery.app", category: "App")
    nonisolated static let app = Logger(subsystem: Log.subsystem, category: "app")

    /// V4.9.4: SwiftData 持久化错误日志
    ///   在 Console.app 过滤 subsystem + category "swiftData" 可看到所有 SwiftData 操作
    nonisolated static let swiftData = Logger(subsystem: Log.subsystem, category: "swiftData")

    /// V4.9.4: 图片加载错误日志
    ///   V4.9.5 async loadImageAsync 失败时用这个 log
    nonisolated static let imageIO = Logger(subsystem: Log.subsystem, category: "imageIO")

    /// V4.9.4: 回收站操作错误日志
    ///   RecycleBinService.recycle / restore / permanentDelete 失败时用
    nonisolated static let recycleBin = Logger(subsystem: Log.subsystem, category: "recycleBin")

    /// V6.22.5: 图片导入流程诊断 (替 ImageImporter.swift 8 个 print)
    ///   Console.app 过滤 subsystem + category "importer" 可看
    nonisolated static let importer = Logger(subsystem: Log.subsystem, category: "importer")

    /// Persistent thumbnail-cache lifecycle and bounded maintenance events.
    nonisolated static let cache = Logger(subsystem: Log.subsystem, category: "cache")

    /// V6.95.1: Tag 颜色调色板计算
    ///   取代 Models/Tag.swift:45,62 的 ad-hoc os.Logger(subsystem: "ImageGallery", category: "Color")
    nonisolated static let color = Logger(subsystem: Log.subsystem, category: "color")
}
