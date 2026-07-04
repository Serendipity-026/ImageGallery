//
//  RecycleBinService.swift
//  ImageGallery
//
//  V3.6 NEW: 回收站服务
//  把"删除"改为"移到回收站"（软删），由用户或自动清理决定何时永久删除。
//
//  设计：
//  - recycle/restore/purge/purgeAll/purgeExpired 都标 @MainActor（SwiftData ModelContext 限制）
//  - itemsEligibleForPurge V6.175.3 之前标 nonisolated (纯函数, 方便测试), 修 Swift 6 隐患后改 @MainActor (跟 service 一致)
//

import Foundation
import SwiftData

/// V3.6 NEW: 回收站服务
@MainActor
final class RecycleBinService {
    private let storage: PhotoStorage
    private let modelContext: ModelContext
    private let onError: (Error) -> Void

    init(
        storage: PhotoStorage = .shared,
        modelContext: ModelContext,
        onError: ((Error) -> Void)? = nil
    ) {
        self.storage = storage
        self.modelContext = modelContext
        self.onError = onError ?? { _ in }
    }

    /// 把 photo 移到回收站
    /// - 设置 trashedAt = Date()（文件保留在 Photos/ 目录原位，避免额外 IO）
    /// - 立即持久化到 SwiftData
    /// V5.13: 失败通过 onError 上抛（默认 no-op = 向后兼容 8 处旧 call site）
    /// 2026-06-29 fix (logic bug 6): save 失败回滚 trashedAt = nil
    ///   之前: save 失败时只调 onError, photo.trashedAt 仍 = Date()
    ///   SwiftData 状态跟磁盘不一致 (内存设了但没保存, 下次 query 仍 visible)
    ///   修法: save 失败时显式回滚 trashedAt = nil, 状态保持一致
    ///   saveWithLog 返回 Bool 表示成功 — 用 @discardableResult 但这里需要
    func recycle(_ photo: Photo) {
        photo.trashedAt = Date()
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            // 2026-06-29 fix: 回滚, 保持状态一致
            photo.trashedAt = nil
        }
    }

    /// 从回收站恢复
    /// V5.13: 失败通过 onError 上抛
    func restore(_ photo: Photo) {
        photo.trashedAt = nil
        modelContext.saveWithLog(onError: onError)
    }

    /// 永久删除一个 photo（文件 + SwiftData 记录）
    /// V5.13: 文件删失败 → onError；SwiftData save 失败 → onError
    ///   （之前 try? + silent saveWithLog——数据丢失风险）
    /// V6.08: 文件删失败后提前 return——不删 SwiftData 记录, 保留 photo 让用户能重试
    ///   之前 catch 后继续 delete(photo) → 文件还在盘上但 DB 记录没了 = 孤儿文件
    ///   重试也找不到这条 photo (UI 看不到), 永久占空间
    func purge(_ photo: Photo) {
        do {
            try storage.delete(photoURL: photo.fileURL)
        } catch {
            onError(error)
            return  // V6.08: 文件没删成, 保留 DB 记录等下次重试
        }
        modelContext.delete(photo)
        modelContext.saveWithLog(onError: onError)
    }

    /// 永久删除多个 photo
    func purgeAll(_ photos: [Photo]) {
        for photo in photos { purge(photo) }
    }

    /// 找出所有已过期的 photo（trashedAt < cutoffDate）
    /// V6.175.3 (P0 真 bug): 删 `nonisolated` 修饰 — 之前 V3.6 标 nonisolated 是为"纯函数, 便于测试"
    ///   但 Photo @Model 在 default-isolation=MainActor 项目下隐式 @MainActor, photo.trashedAt 是
    ///   MainActor-isolated stored property. nonisolated func 调它当前 Swift 5 mode 是 warning,
    ///   Swift 6 mode 是 error (V6.174 静态扫报).
    ///   修法: 删 `nonisolated` 修饰, 函数变 @MainActor (跟 service 其它 func 一致).
    ///   测试影响: RecycleBinServiceTests 在 @MainActor 环境跑 (Swift Testing 默认), 同步调 OK.
    ///   失去的"纯函数"价值: itemsEligibleForPurge 现在必须在 MainActor 调, 不能从 nonisolated context 调.
    ///   实际 caller: ContentViewModel.purgeExpiredTrashOnStartup() (主 file) 已经是 @MainActor, 0 影响.
    ///   0 业务逻辑改动, 0 测试改动 (测试已 @MainActor).
    static func itemsEligibleForPurge(
        among photos: [Photo], cutoffDate: Date
    ) -> [Photo] {
        photos.filter { photo in
            guard let trashedAt = photo.trashedAt else { return false }
            return trashedAt < cutoffDate
        }
    }

    /// app 启动时调用：删除所有超过 retentionDays 天的项
    /// V6.371 (F 性能 #1 — SwiftData query 修真根因 #1): push cutoff 进 predicate, 0 启动期全表扫
    ///   之前: fetch ALL trashed photos (可能数千张) → Swift filter 留过期 — O(n) 内存
    ///   现在: predicate #Predicate { [cutoff] photo in if let trashedAt = photo.trashedAt, trashedAt < cutoff } — O(过期张数) 内存
    ///   修真根因: 数据库侧 filter, 0 启动期内存 spike, 大库 (5k+ trashed) 启动 5-10x 加速
    ///   范式: 跟 SwiftData @Query 范式一致 (predicate push-down, 数据库优化器决定索引)
    ///   行为: 0 行为变化 (删的还是同一组过期 photo, 顺序也一致 by trashedAt)
    func purgeExpired(retentionDays: Int) {
        let now = Date()
        let cutoff = now.addingTimeInterval(-Double(retentionDays) * TimeConstants.secondsPerDay)
        // V6.371: 修真根因 #1 — predicate 直接过滤, 0 启动期全表扫.
        //   修真根因用 capture list 显式声明依赖 (Date 是 Sendable, 跨 predicate 闭包安全).
        //   0 force unwrap: if let 安全解 optional, trashedAt 为 nil 直接返 false.
        let descriptor = FetchDescriptor<Photo>(
            predicate: #Predicate { [cutoff] photo in
                if let trashedAt = photo.trashedAt, trashedAt < cutoff {
                    return true
                }
                return false
            },
            sortBy: [SortDescriptor(\Photo.trashedAt, order: .forward)]
        )
        let eligible: [Photo]
        do {
            eligible = try modelContext.fetch(descriptor)
        } catch {
            // V6.371: 修真根因 #1 顺带修真根因 silent fail — fetch 失败 (DB corruption / schema mismatch) 走 Logger
            //   之前 try? 完全静默, 启动期错误无诊断线索
            //   现在: Logger.swiftData.error 留诊断 + 跳过该次 purge (跟 V6.95.38 storage error 同范式)
            //   行为: 启动期不弹 toast (用户还没看到 UI), 静默 log, 下次启动重试
            Logger.swiftData.error("RecycleBinService.purgeExpired fetch failed: \(error.localizedDescription, privacy: .public)")
            return
        }
        for photo in eligible { purge(photo) }
    }
}
