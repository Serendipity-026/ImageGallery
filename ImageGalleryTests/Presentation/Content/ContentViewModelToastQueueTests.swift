//
//  ContentViewModelToastQueueTests.swift
//  ImageGalleryTests
//
import Testing
import Foundation
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct ContentViewModelToastQueueTests {

    @MainActor
    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()
    private static let userSettingsKeys: [String] = [
        "viewModeRaw", "showSidebar", "showDetail", "accentColorID",
        "trashRetentionDays", "appearanceMode", "thumbnailSize",
        "sidebarSelection", "sortOption", "thumbnailLayoutMode",
        "sidebarColumnWidth", "detailColumnWidth", "autoDeduplicate",
        "autoGenerateThumbnails", "defaultExportFormat",
        "defaultExportQuality", "scrollAnchorPhotoID"
    ]
    private static func isolatedModel() -> ContentViewModel {
        for key in userSettingsKeys {
            isolatedDefaults.removeObject(forKey: key)
        }
        return ContentViewModel(settings: UserSettings(defaults: isolatedDefaults))
    }

    @Test func dismissingAnActionDoesNotDiscardItsResult() throws {
        let model = Self.isolatedModel()
        model.enqueueToast("undo", undoAction: { [weak model] in
            model?.enqueueToast("retry", type: .error)
        })
        let original = try #require(model.toastQueue.first)
        original.undoAction?()
        model.scheduleDismissToast(id: original.id)
        #expect(model.toastQueue.first?.message == "retry")
        #expect(model.lifecycle.toastDismissTask == nil)
        model.enqueueToast("done")
        model.scheduleDismissToast(id: original.id)
        #expect(model.lifecycle.toastDismissTask != nil)
        model.scheduleDismissToast()
    }

    // MARK: - 已有正确行为 (回归保护)

    /// 初始: queue 空, toast dismiss task nil
    @Test func failedUndoKeepsItsActionUntilTheTargetChanges() throws {
        let model = Self.isolatedModel()
        var attempts = 0
        model.undoManager.registerUndoOnlyResult(description: "edit", undo: { attempts += 1; return false })
        model.enqueueToast("edited", undoAction: model.undoManager.undoActionForCurrentEntry())
        let original = try #require(model.toastQueue.first)
        original.undoAction?()
        #expect(attempts == 1)
        #expect(model.toastQueue.first?.id == original.id)
        model.undoManager.registerUndoOnlyResult(description: "next", undo: { true })
        #expect(model.toastQueue.isEmpty)
        original.undoAction?()
        #expect(model.undoManager.undoDescription == "next")
    }

    @Test func initialStateIsEmpty() {
        let model = Self.isolatedModel()
        #expect(model.toastQueue.isEmpty)
        #expect(model.lifecycle.toastDismissTask == nil)
    }

    /// 第 1 个 toast 入队: queue.count == 1, scheduleDismiss 触发, toast dismiss task 不为 nil
    @Test func firstEnqueueSchedulesTask() {
        let model = Self.isolatedModel()
        model.enqueueToast("first")
        #expect(model.toastQueue.count == 1)
        #expect(model.lifecycle.toastDismissTask != nil, "第 1 个 toast 入队应 schedule dismiss")
    }

    @Test func actionableAndErrorFeedbackDoesNotExpireUnseen() {
        let model = Self.isolatedModel()
        model.enqueueToast("passive")
        #expect(model.lifecycle.toastDismissTask != nil)
        model.enqueueToast("undo", undoAction: {})
        #expect(model.lifecycle.toastDismissTask == nil)
        #expect(model.toastQueue.first?.undoAction != nil)
        model.enqueueToast("error", type: .error)
        #expect(model.lifecycle.toastDismissTask == nil)
        model.scheduleDismissToast()
        #expect(model.toastQueue.isEmpty)
        model.enqueueToast("passive again")
        #expect(model.lifecycle.toastDismissTask != nil)
    }

    /// scheduleDismissToast 主动 dismiss 移除队首
    /// V6.166.16 (P0 fix): V6.95.37 K.1.1 修后 enqueueToast 总是替换队首, 2 次 enqueue 实际 queue.count == 1
    ///   之前 (bug): 2 次 enqueue 累积 queue.count == 2
    ///   修复后: 第 2 次 enqueue 替换队首, queue.count = 1 (新 toast)
    ///   scheduleDismissToast 移除队首 → queue.count = 0
    @Test func scheduleDismissToastRemovesFirst() {
        let model = Self.isolatedModel()
        model.enqueueToast("first")
        model.enqueueToast("second")
        // V6.95.37 K.1.1 修复后: 总是替换队首, 2 次 enqueue 后 queue.count = 1
        #expect(model.toastQueue.count == 1, "V6.95.37 修复后新 toast 替换队首, queue.count = 1")

        model.scheduleDismissToast()
        #expect(model.toastQueue.count == 0, "主动 dismiss 移除 1 个")
    }

    // MARK: - K.1.1 bug 验证 (red → green)

    /// V6.95.37 K.1.1 bug 复现: 第 2 个 toast 入队后, 当前实现不替换队首
    ///   现状 (bug): queue = [a, b], queue.first = a (旧 toast 仍显示)
    ///   用户期望: 旧 toast 被新 toast 立即替换 (Photos 范式)
    ///   修复后: queue.first 应 = b (新 toast 立即显示)
    ///
    /// 注意: 当前 assertion 写的是"用户期望"行为, 当前实现会让测试 fail
    /// 这是 red→green 验证 — 修复 enqueueToast 后测试自动 pass
    @Test func secondEnqueueShouldReplaceFirst() {
        let model = Self.isolatedModel()
        model.enqueueToast("a")
        #expect(model.toastQueue.first?.message == "a")
        model.enqueueToast("b")
        // K.1.1 期望: queue.first 立即变成 "b" (Photos 范式)
        // 当前 (bug): queue.first 仍是 "a" (等旧 dismiss 才轮到)
        #expect(model.toastQueue.first?.message == "b", "新 toast 入队后应立即替换队首显示 (Photos 范式)")
    }

    /// V6.95.37 K.1.1 bug 复现: 多个 toast 连续入队, queue 不应无限增长
    ///   现状 (bug): enqueue 5 个 toast → queue.length = 5, 全部等旧 dismiss 才显示
    ///   修复后: 每次新 toast 替换队首, queue 长度保持 1
    @Test func rapidEnqueueDoesNotGrowQueue() {
        let model = Self.isolatedModel()
        for i in 1...5 {
            model.enqueueToast("toast \(i)")
        }
        // 修复后: queue 长度 = 1 (最新 toast), 旧 4 个被替换
        // 当前 (bug): queue 长度 = 5, 全部排队等
        #expect(model.toastQueue.count <= 1, "新 toast 应立即替换旧 toast, queue 不应累积")
        #expect(model.toastQueue.first?.message == "toast 5", "queue.first 应是最新 toast")
    }

    /// V6.95.37 K.1.1: 第 2 个 toast 入队后, toast task 应被重新 schedule
    ///   现状 (bug): toast task 保持旧引用 (旧 task 仍等原本 duration)
    ///   修复后: toast task 是新 task (cancel 旧 task, 重新 schedule)
    /// 注: Task 引用对比在跨 async context 中不稳定, 我们改测
    /// "toast task 不为 nil 且对应新 toast duration" — 通过 schedule 后
    /// 立即调 scheduleDismissToast 验证 (修复后 0 旧 toast 等 0.1s 仍能立即 removeFirst)
    @Test func secondEnqueueReschedules() {
        let model = Self.isolatedModel()
        model.enqueueToast("a", duration: .long)  // 5s
        model.enqueueToast("b", duration: .short) // 2s
        // 修复后: queue.first = "b" + toast task = 新 task (用 2s duration)
        // 调 scheduleDismissToast 不应阻塞, 立即 removeFirst
        model.scheduleDismissToast()
        #expect(model.toastQueue.isEmpty, "修复后 scheduleDismissToast 立即清空 (旧 toast 已被替换)")
    }

    @Test func repeatedCoalescedFeedbackUpdatesTheVisibleToastInPlace() {
        let model = Self.isolatedModel()
        model.enqueueToast("评分为 3 星", coalescingKey: "batch.rating")
        let originalID = model.toastQueue.first?.id

        model.enqueueToast("评分为 4 星", coalescingKey: "batch.rating")

        #expect(model.toastQueue.count == 1)
        #expect(model.toastQueue.first?.id == originalID)
        #expect(model.toastQueue.first?.message == "评分为 4 星")
    }
}
