//
//  SwiftDataLogging.swift
//  ImageGallery
//
//  SwiftData save/fetch helpers with unified logging.
//

import Foundation
import SwiftData
import os

// MARK: - SwiftData ModelContext 统一错误处理

extension ModelContext {
    /// Saves the context and logs SwiftData failures.
    /// - 成功：返回 true
    /// - 失败：Logger.swiftData.error 输出 + 返回 false
    /// - 用 @discardableResult：调用方可忽略返回值
    @discardableResult
    func saveWithLog(onError: ((Error) -> Void)? = nil) -> Bool {
        do {
            try save()
            return true
        } catch {
            Logger.swiftData.error("SwiftData save failed: \(error.localizedDescription, privacy: .private)")
            onError?(error)
            return false
        }
    }

    /// Fetches the first matching model and logs SwiftData failures.
    /// - 成功找到: 返回第一个 match
    /// - 成功但空: 返回 nil
    /// - 失败 (DB corruption / schema mismatch): Logger.swiftData.error + 返回 nil
    func fetchFirst<T: PersistentModel>(
        _ type: T.Type,
        predicate: Predicate<T>? = nil
    ) -> T? {
        do {
            var descriptor = FetchDescriptor<T>()
            if let predicate { descriptor.predicate = predicate }
            return try fetch(descriptor).first
        } catch {
            Logger.swiftData.error("SwiftData fetchFirst failed (\(String(describing: T.self), privacy: .public)): \(error.localizedDescription, privacy: .private)")
            return nil
        }
    }
}
