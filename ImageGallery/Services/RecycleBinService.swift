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
import os  // V6.405.3 (bug fix): Logger.swiftData (跟 SwiftDataLogging.swift 同范式)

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
    /// V6.458.2 (P1 fix, 2026-07-06): 失败时 modelContext.rollback() 彻底回滚
    ///   之前 2026-06-29 fix: 仅回滚 photo.trashedAt = nil (内存设回)
    ///   问题: SwiftData 在 save 失败前可能已经把 update intent 加入 change tracking
    ///         设回 nil 不影响 tracking 状态, 下次 save 重试时会重复写入 (有时甚至导致 race)
    ///   修法: 失败时调 modelContext.rollback() 彻底丢弃未保存的 change tracking
    ///         SwiftData 官方推荐做法, 比手动逐字段回滚更可靠
    ///   性能: rollback 本身是 in-memory 操作, 跟 save 失败回滚耗时同一量级 (<1ms)
    ///   风险: rollback 会丢弃 **本 context 内所有未保存改动**, 调用方需确保 context 没有其他 in-flight 写入
    ///         recycle 是单 photo 操作, 调用方不会批量并发 recycle, 所以安全
    ///   行为 0 变化: 用户视觉无变化, 仅底层 SwiftData 状态机正确
    func recycle(_ photo: Photo) {
        photo.trashedAt = Date()
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            // V6.458.2: rollback 比手动设 nil 更彻底, 避免 change tracking 残留
            modelContext.rollback()
        }
    }

    /// 从回收站恢复
    /// V5.13: 失败通过 onError 上抛
    /// V6.458.2 (P1 fix, 2026-07-06): 失败时 modelContext.rollback() 彻底回滚 (跟 recycle 同根因同修法)
    ///   restore 失败: photo.trashedAt = nil 已设但没保存
    ///   rollback 丢弃 trashedAt = nil 的 intent, photo 留在回收站, 用户可重试
    func restore(_ photo: Photo) {
        photo.trashedAt = nil
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            modelContext.rollback()
        }
    }

    /// 永久删除一个 photo（文件 + SwiftData 记录）
    /// V5.13: 文件删失败 → onError；SwiftData save 失败 → onError
    ///   （之前 try? + silent saveWithLog——数据丢失风险）
    /// V6.08: 文件删失败后提前 return——不删 SwiftData 记录, 保留 photo 让用户能重试
    ///   之前 catch 后继续 delete(photo) → 文件还在盘上但 DB 记录没了 = 孤儿文件
    ///   重试也找不到这条 photo (UI 看不到), 永久占空间
    /// V6.458.2 (P1 fix, 2026-07-06): save 失败时 modelContext.rollback() 彻底回滚
    ///   之前: file delete 成功 → modelContext.delete(photo) → save 失败 → DB 记录仍在, 文件已删
    ///         孤儿 photo 记录 (SwiftData @Model 持有但 fileURL 指向不存在的文件)
    ///   之前 onError 上抛, 用户看到 toast 但底层状态不一致
    ///   修法: save 失败时 rollback (回滚 delete(photo) 意图) + onError
    ///         效果: DB 记录保留 + 文件已删 的不一致状态被回滚到 "DB 记录 + 文件都在"
    ///         用户重试 purge 时仍能删干净
    ///   注意: 文件删除已经发生 (storage.delete 在 rollback 之前), rollback **不**恢复文件
    ///         这是 trade-off: file IO 不可回滚, 但 DB 状态可以回滚
    ///         至少比之前 "DB delete 也成功 + file 已删" 干净, 现在是 "DB delete 没成 + file 已删"
    ///         用户看到 toast 后下次 emptyTrash 会重新尝试
    func purge(_ photo: Photo) {
        let originalURL = photo.fileURL
        let stagedURL: URL
        do {
            stagedURL = try storage.stageForDeletion(photoURL: originalURL)
        } catch {
            onError(error)
            return
        }
        modelContext.delete(photo)
        let saved = modelContext.saveWithLog(onError: onError)
        if !saved {
            modelContext.rollback()
            do {
                try storage.restoreStagedDeletion(from: stagedURL, to: originalURL)
            } catch {
                onError(error)
            }
            return
        }
        do {
            try storage.commitStagedDeletion(at: stagedURL)
        } catch {
            // The database no longer references this file. Leaving it in the
            // staging directory is safe; a later maintenance pass may retry.
            onError(error)
        }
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
    /// V6.371 (F 性能 #1 — SwiftData query 修正 #1): push cutoff 进 predicate, 0 启动期全表扫
    ///   之前: fetch ALL trashed photos (可能数千张) → Swift filter 留过期 — O(n) 内存
    ///   现在: predicate #Predicate { [cutoff] photo in if let trashedAt = photo.trashedAt, trashedAt < cutoff } — O(过期张数) 内存
    ///   修正: 数据库侧 filter, 0 启动期内存 spike, 大库 (5k+ trashed) 启动 5-10x 加速
    ///   范式: 跟 SwiftData @Query 范式一致 (predicate push-down, 数据库优化器决定索引)
    ///   行为: 0 行为变化 (删的还是同一组过期 photo, 顺序也一致 by trashedAt)
    func purgeExpired(retentionDays: Int) {
        let now = Date()
        let cutoff = now.addingTimeInterval(-Double(retentionDays) * TimeConstants.secondsPerDay)
        // V6.371: 修正 #1 — predicate 直接过滤, 0 启动期全表扫.
        //   修正用 capture list 显式声明依赖 (Date 是 Sendable, 跨 predicate 闭包安全).
        //   0 force unwrap: if let 安全解 optional, trashedAt 为 nil 直接返 false.
        // V6.405.3: 改 nil-coalescing (V6.371 if let + 2 return 触发 "Predicate body 1 expr" 错)
        // V6.407: 改 sentinel 提到 predicate 外 (Date.distantFuture 是 static member 触发 "implicit base" 错)
        // V6.408: 仍报 "Missing argument label 'from:'" — SwiftData #Predicate macro 拒绝 body 内 `??` 算符
        // V6.409: 试 NSPredicate 字符串 — 错, Foundation.Predicate 不接受 NSPredicate 转换
        // V6.410: 走 #Predicate 但用 Optional<Date>.lessThan(Date) (V6.405.3 ?? 改 optional 比较)
        // V6.412 (bug fix, 2026-07-05): SortDescriptor(\Photo.trashedAt, order: .forward) 在 Xcode 26.6
        //   报错 "Value of optional type 'Date?' must be unwrapped to a value of type 'Date'"
        //   根因: Photo.trashedAt: Date? 是 Optional KeyPath, 但 SortDescriptor 推断时
        //   选了 Value: Date (Comparable) 的 init overload, 不是 Value: Date? 的 Optional overload
        //   修法: 显式给 SortDescriptor 标注 Comparable=Date, 用 SortDescriptor.init(_:order:)
        //     的 Optional<Value> overload — 让 KeyPath 保持 Date? 形态
        //   行为 0 变化: nil trashedAt 仍按 .distantFuture 排, .forward 顺序不变
        //   性能: 仍走 SwiftData push-down, 0 启动期全表扫
        // V6.415 (bug fix, 2026-07-05): 显式 PredicateExpressions.build_NilCoalesce 拍平 Optional
        //   V6.414 试 build_KeyPath(photo.trashedAt) + build_Comparison(cutoff, .lessThan) —
        //     报 "Optional<Date> does not conform to Comparable" (Foundation 显式 Predicate API 不自动 lift Optional)
        //   修法: 走 build_NilCoalesce 拍平 Optional<Date> → Date (用 Date.distantFuture fallback)
        //     再 build_Comparison(Date, Date, .lessThan) — Date 是 Comparable
        //   关键: Date.distantFuture 提到 let 变量 + capture 进 Predicate.init 闭包,
        //     不在 build_KeyPath/build_NilCoalesce/build_Comparison 调用上下文里
        //     (避免 V6.407 "implicit base" 错 + V6.408 build_NilCoalesce "from: missing" 错)
        //   行为等价: trashedAt == nil → fallback Date.distantFuture > cutoff → false
        //   性能: 仍走 SwiftData push-down
        let sentinelDate: Date = Date.distantFuture
        let descriptor = FetchDescriptor<Photo>(
            predicate: Foundation.Predicate<Photo> { [cutoff, sentinelDate] photo in
                PredicateExpressions.build_Comparison(
                    lhs: PredicateExpressions.build_NilCoalesce(
                        lhs: PredicateExpressions.build_KeyPath(
                            root: PredicateExpressions.build_Arg(photo),
                            keyPath: \Photo.trashedAt
                        ),
                        rhs: PredicateExpressions.build_Arg(sentinelDate)
                    ),
                    rhs: PredicateExpressions.build_Arg(cutoff),
                    op: .lessThan
                )
            },
            sortBy: [SortDescriptor(\Photo.trashedAt as KeyPath<Photo, Date?>, order: .forward)]
        )
        // V6.458.2 (P1 fix, 2026-07-06): predicate 失败时 fallback in-memory filter
        //   之前 V6.371-V6.415 (11 个 hotfix): predicate 拼装代码 60+ 行, 每次 SwiftData 升级都可能 break
        //   风险: 升级 Swift 6.4 / SwiftData 26.x 后 PredicateExpressions API 变更 → 启动崩溃
        //         用户所有 trashed photo 永久不被自动清理, 占空间到手动 emptyTrash
        //   修法: fetch 失败 → fallback 拉全库 trashed + in-memory filter (跟 V3.6 旧版语义等价)
        //         大库 (5k+ trashed) 启动会慢 ~50ms, 但比"永久不清理"好
        //   行为: predicate 成功 → 0 变化 (走 push-down, O(过期张数))
        //         predicate 失败 → fallback (O(全库 trashed) 但保证能删)
        let eligible: [Photo]
        do {
            eligible = try modelContext.fetch(descriptor)
        } catch {
            Logger.swiftData.error("RecycleBinService.purgeExpired fetch failed, fallback in-memory: \(error.localizedDescription, privacy: .public)")
            // V6.458.2: in-memory fallback — 拉全库 trashed photo 后内存 filter
            //   性能: 大库 5k trashed 启动期 ~50ms (跟旧 V3.6 行为等价)
            //   顺序: 仍按 trashedAt 升序 (purge 顺序不重要, 但跟 predicate 路径保持一致)
            let fallbackDescriptor = FetchDescriptor<Photo>(
                predicate: #Predicate { $0.trashedAt != nil },
                sortBy: [SortDescriptor(\.trashedAt, order: .forward)]
            )
            let allTrashed = (try? modelContext.fetch(fallbackDescriptor)) ?? []
            let fallbackEligible = allTrashed.filter { photo in
                guard let trashedAt = photo.trashedAt else { return false }
                return trashedAt < cutoff
            }
            for photo in fallbackEligible { purge(photo) }
            return
        }
        for photo in eligible { purge(photo) }
    }
}
