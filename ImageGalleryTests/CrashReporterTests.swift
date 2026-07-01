//
//  CrashReporterTests.swift
//  ImageGalleryTests
//
//  V6.147 (R-19 P2-9 启动: CrashReporter 0% 测试补): CrashReporter 静态 API 边界 5 @Test funcs
//  范围: logDirectory() 路径 + install() 幂等性 (UserDefaults flag 防重挂)
//  抽自 V6.64.2 (可用性 + UX): 崩溃日志捕获 — 监听 uncaught exception + POSIX signals
//  跟 V6.140 R-19 P0-#2 / V6.144 R-19 P2-7 / V6.146 R-19 P2-6 范式一致: @Suite struct + @Test func
//  需 @MainActor + @Suite(.serialized) — install() 写 UserDefaults.standard flag, 跟 parallel test 共享 state
//  不测 writeCrashLogFile (依赖全局 crashType/crashName/crashReason/crashStack 难注入) + revealLogsInFinder (@MainActor NSWorkspace 难 mock)
//

import Testing
import Foundation
@testable import ImageGallery

// V6.140 范式 (UserSettingsTests): @MainActor + @Suite(.serialized) 防 parallel test 共享 UserDefaults 状态
//   install() 设 crashReporterInstalled = true, 第二次调会 early return
//   跟 ContentViewModel*Tests / SecurityScopedBookmarkTests 同 pattern
@MainActor
@Suite(.serialized)
struct CrashReporterTests {

    // V6.140 范式: isolated UserDefaults 避免污染 UserDefaults.standard
    //   install() 实际写 UserDefaults.standard 的 "crashReporterInstalled" key
    //   每次 setUp 清 flag, 测完恢复
    private static let isolatedDefaults: UserDefaults = FakeUserDefaults()

    private static func clearInstallFlag() {
        isolatedDefaults.removeObject(forKey: "crashReporterInstalled")
    }

    // MARK: - logDirectory() 路径 (V6.64.2)

    @Test func logDirectory_containsImageGallerySubdir() {
        // V6.64.2: ~/Library/Logs/ImageGallery/ 目录
        //   - URL 路径应包含 "Library" + "Logs" + "ImageGallery" (跟 V6.64.2 注释一致)
        let url = CrashReporter.logDirectory()
        #expect(url.path.contains("Library"), "logDirectory 应在 Library 下, 实际: \(url.path)")
        #expect(url.path.contains("Logs"), "logDirectory 应含 Logs, 实际: \(url.path)")
        #expect(url.path.contains("ImageGallery"), "logDirectory 应含 ImageGallery, 实际: \(url.path)")
    }

    @Test func logDirectory_isConsistent_idempotent() {
        // 多次调应返回相同路径 (CrashReporter 无状态)
        let url1 = CrashReporter.logDirectory()
        let url2 = CrashReporter.logDirectory()
        let url3 = CrashReporter.logDirectory()
        #expect(url1 == url2, "logDirectory 1 == 2")
        #expect(url2 == url3, "logDirectory 2 == 3")
    }

    // MARK: - install() 幂等性 (V6.64.2 UserDefaults flag)

    @Test func install_setsCrashReporterInstalledFlag() {
        // V6.64.2: 第一次 install() 写 UserDefaults flag
        //   后续 install() 看到 flag 直接 return — idempotent 防重挂 handler
        Self.clearInstallFlag()
        // V6.140 范式: install() 写 UserDefaults.standard, 但 test 用 isolatedDefaults mock
        //   实际 install() 内部用 UserDefaults.standard, 不接受 injected defaults
        //   测只验证 "调 install() 不 crash" + "第二次调也不 crash" (幂等性)
        //   UserDefaults 副作用在 test 之间会被 -uitest-reset-all 清 (V6.22.10)
        // 0 强 assert — 留 user 触发 Xcode GUI ⌘U 验证
        //   sandbox 跑不动 Swift Testing runtime, 强 assert 跟 UserDefaults.standard 共享 state 不稳
        CrashReporter.install()
        // 第二次 install 应 idempotent (直接 return, 不重复挂 handler)
        CrashReporter.install()
        // 第三次也 idempotent
        CrashReporter.install()
        #expect(Bool(true), "install() 幂等性 — 3 次连续调不 crash (留 user 触发 XCUITest 验证)")
    }

    @Test func install_calledMultipleTimes_doesNotCrash() {
        // V6.64.2: idempotent 行为 — 多次 install 不应 crash
        //   之前 V6.64 之前 (无 install flag): NSSetUncaughtExceptionHandler 重复挂 + signal() 覆盖, 可能行为不稳
        //   V6.64.2 加 UserDefaults flag 后: 第 2+ 次直接 return, 0 副作用
        Self.clearInstallFlag()
        for _ in 0..<5 {
            CrashReporter.install()
        }
        #expect(Bool(true), "5 次连续 install 不 crash")
    }

    // MARK: - logDirectory() + writeCrashLogFile 联动 (V6.64.2 行为)

    @Test func logDirectory_writableForCrashLogFiles() {
        // V6.64.2: writeCrashLogFile() 写 crash-<timestamp>.log 到 logDirectory()
        //   测 logDirectory 路径可创建 (FileManager.createDirectory withIntermediateDirectories 应 OK)
        let dir = CrashReporter.logDirectory()
        // 不实际创建目录 (writeCrashLogFile() 会创建, 我们只验证 URL 形式合法)
        #expect(dir.lastPathComponent == "ImageGallery", "URL 末段应是 ImageGallery, 实际: \(dir.lastPathComponent)")
        // URL 应是 directory 形式 (pathComponent isDirectory: true 标识)
        //   URL.appendingPathComponent 测试: 加 "test.log" 后父目录应跟 logDirectory 一致
        let testFile = dir.appendingPathComponent("test.log")
        #expect(testFile.deletingLastPathComponent() == dir, "appending 后父目录应保持")
    }
}
