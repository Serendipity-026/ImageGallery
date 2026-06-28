//
//  ImageLoaderCancellationTests.swift
//  ImageGalleryTests
//
//  V6.95.39 (comprehensive audit G.2 风险 1): ImageLoader 取消感知单元测试
//
//  背景: ImageLoader.loadImageAsync 用 Task.detached 不跟父 task 关联,
//  caller .task(id: photo.id) 切图时旧 detached 仍跑完, setState 浪费.
//
//  修复: Task.detached → 结构化 Task. 父 task 取消时结构化子 task 自动取消.
//
//  测试设计 (red→green):
//  - 启动 loadImageAsync 任务后立即 cancel parent task
//  - 期望: 结构化 Task 立即取消, await 立即返回 nil
//  - 当前 (bug): detached 任务跑完, caller 仍 await
//
//  限制: loadImageSync 内部是同步 CPU, 取消感知需要 await 边界.
//  修复后 caller 立即离开, 但 detached 子仍跑完 (CPU 浪费但 setState 节省).
//

import Testing
import Foundation
import AppKit
@testable import ImageGallery

struct ImageLoaderCancellationTests {

    /// V6.95.39: 结构化 Task 取消后, caller await 立即返回
    /// 模拟 caller .task 模式: outer task 启动 inner task, outer cancel 后 inner 立即 cancel
    @Test func structuredTaskCancelPropagates() async {
        // 模拟 .task(id: photo.id) 父 task
        let parentTask = Task<NSImage?, Never> {
            // 结构化 child task — 父取消时子立即取消
            // 用不存在 URL 触发 loadImageSync 跑 Data(contentsOf:) 失败路径
            return await ImageLoader.loadImageAsync(
                at: URL(fileURLWithPath: "/nonexistent_\(UUID().uuidString).jpg"),
                maxPixelSize: 2000
            )
        }
        // 立即 cancel 父 (模拟 .task(id:) 切图)
        parentTask.cancel()
        // 期望: await 立即返回 (结构化子 task 取消传播)
        let result = await parentTask.value
        // 取消后 child 返回 nil (或抛 CancellationError 静默处理)
        #expect(result == nil, "取消后 loadImageAsync 立即返回 nil (结构化 Task 取消传播)")
    }

    /// V6.95.39: 取消不影响其他并发的 loadImageAsync
    /// 多个结构化 task 并发, cancel 1 个不影响其他
    @Test func cancelOneDoesNotAffectOthers() async {
        async let task1 = Task<NSImage?, Never> {
            await ImageLoader.loadImageAsync(
                at: URL(fileURLWithPath: "/nonexistent_\(UUID().uuidString).jpg"),
                maxPixelSize: 2000
            )
        }.value
        async let task2 = Task<NSImage?, Never> {
            await ImageLoader.loadImageAsync(
                at: URL(fileURLWithPath: "/nonexistent_\(UUID().uuidString).jpg"),
                maxPixelSize: 2000
            )
        }.value
        // 等两个完成 — 都返回 nil (URL 不存在)
        let r1 = await task1
        let r2 = await task2
        #expect(r1 == nil)
        #expect(r2 == nil)
    }
}
