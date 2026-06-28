//
//  SwiftDataLogging.swift
//  ImageGallery
//
//  V4.9.4 NEW: SwiftData 统一错误处理 + os.Logger 封装
//
//  之前 26 处 try? modelContext.save() 静默吞错——保存失败用户无感知
//  改成 ModelContext.saveWithLog() 统一封装：
//  - 成功 → 不做任何事（@discardableResult）
//  - 失败 → Logger.swiftData.error 输出 + 返回 false（调用方可选处理）
//
//  后续要加：
//  - ModelContext.deleteWithLog(_:) 一致的删除日志
//  - ModelContext.fetchWithLog<T>(...) 带 fallback 的 fetch
//

import Foundation
import SwiftData
import os

// MARK: - Logger 集中化 (V6.95.1, audit C23)
//   移至 ImageGallery/Log.swift 统一管理 (7 个 category: app / swiftData / imageIO / recycleBin / popoverDebug / importer / color)
//   Log.subsystem 统一为 "com.iridescent.ImageGallery" (取代了之前的 3 个不一致字符串)

// MARK: - SwiftData ModelContext 统一错误处理

extension ModelContext {
    /// V4.9.4: 统一 SwiftData save 错误处理
    /// - 成功：返回 true
    /// - 失败：Logger.swiftData.error 输出 + 返回 false
    /// - 用 @discardableResult：调用方可忽略返回值
    ///
    /// 用法：
    /// ```swift
    /// // 之前: try? modelContext.save()
    /// // 现在: modelContext.saveWithLog()
    ///
    /// // 如需知道是否成功：
    /// let success = modelContext.saveWithLog()
    /// ```
    @discardableResult
    func saveWithLog(onError: ((Error) -> Void)? = nil) -> Bool {
        do {
            try save()
            return true
        } catch {
            Logger.swiftData.error("SwiftData save failed: \(error.localizedDescription, privacy: .public)")
            onError?(error)
            return false
        }
    }

    /// V6.68 (Q9 错误处理统一): fetch first match with logging
    /// - 成功找到: 返回第一个 match
    /// - 成功但空: 返回 nil
    /// - 失败 (DB corruption / schema mismatch): Logger.swiftData.error + 返回 nil
    ///   替代 try? modelContext.fetch(...).first 的静默模式 — 失败时留诊断线索
    ///
    /// 用法:
    /// ```swift
    /// // 之前: let folder = (try? modelContext.fetch(FetchDescriptor<Folder>(predicate: ...)))?.first
    /// // 现在: let folder = modelContext.fetchFirst(Folder.self, predicate: #Predicate { $0.id == id })
    /// ```
    func fetchFirst<T: PersistentModel>(
        _ type: T.Type,
        predicate: Predicate<T>? = nil
    ) -> T? {
        do {
            var descriptor = FetchDescriptor<T>()
            if let predicate { descriptor.predicate = predicate }
            return try fetch(descriptor).first
        } catch {
            Logger.swiftData.error("SwiftData fetchFirst failed (\(String(describing: T.self), privacy: .public)): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
