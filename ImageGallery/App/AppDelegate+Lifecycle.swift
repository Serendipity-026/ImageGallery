//
//  AppDelegate+Lifecycle.swift
//  ImageGallery
//
//  V6.142 (UI refactor 5/?): AppDelegate lifecycle 段抽 3 file 之一
//  原位置 ImageGalleryApp.swift L62-75 (willFinish) + L77-117 (didFinish) + L175-186 (willTerminate + shouldTerminate)
//  含 4 func: applicationWillFinishLaunching / applicationDidFinishLaunching /
//             applicationWillTerminate / applicationShouldTerminateAfterLastWindowClosed
//  didFinishLaunching 调 self?.attachToAllWindows() — 实现挪 AppDelegate+WindowFrame.swift
//  跟 V6.128 抽 8 extension 到 BodyModifiers.swift / V6.141 抽 3 sheet extension 范式一致
//

import AppKit
import SwiftData  // V6.94.0: ModelConfiguration 用
import os  // NSLog

extension AppDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // V6.94.0: 不调 super.perform — NSObject 没有默认 applicationWillFinishLaunching 实现
        //   (NSApplicationDelegate 是 protocol, 协议方法默认实现就是空)

        // 挂在 willFinish，保证 AppKit 启动期 NSException / SIGTRAP 也能落本地日志。
        CrashReporter.install()

        // V6.461 (P0, 2026-07-08): 关 macOS window state restoration
        //   症状: launch 时 macOS 恢复 window state (含 SwiftUI .searchable() 的 com.apple.SwiftUI.search toolbar item),
        //         接着 SwiftUI 渲染又加同一个 item, NSToolbar assertion 崩在 _insertNewItemWithItemIdentifier
        //   修法 3 层:
        //     1. 删 saved state 文件 (sledgehammer): macOS 在 sandbox 容器 tmp/ 下的 .savedState 目录
        //        含 toolbar 二进制状态, 即使 .restorationBehavior(.disabled) 在 sandbox 路径上有时仍被读
        //        willFinish 在 Apple Event 之前跑, 删完 AppKit 找不到 state 就不还原 → 0 crash
        //     2. 关 macOS Quit Always Keeps Windows — frame 由 V3.7.1 自管 4 key UserDefaults 持久化
        //     3. 单 window 也加 isRestorable=false (AppDelegate+WindowFrame.swift attach(to:))
        if let bundleID = Bundle.main.bundleIdentifier {
            Self.removeSavedApplicationState(bundleID: bundleID)
        }
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        // V6.461 防御: 单 window 也加 isRestorable=false — 即便全局 default 被改也不恢复这个 window
        //   实现: AppDelegate+WindowFrame.swift attach(to:) 里设 (V6.461 +2 行)

        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-store") {
            // V6.94.0: 用 ModelConfiguration 默认 url (跟 ImageGalleryApp.init 同一路径) — 单一真相源
            let config = ModelConfiguration()
            try? FileManager.default.removeItem(at: config.url)
            // V6.94.0: 删 WAL files (.store-shm + .store-wal) — SQLite lock 残留
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
            NSLog("V6.94.0: reset SwiftData store at \(config.url) for XCUITest")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // V6.22.10 (XCUITest): UI test launch arg 解析 — 在 setUp/tearDown 之前清 UserDefaults
        //   launch arg 在 appDidFinishLaunching 早期解析, 比 UserSettings init 早
        //   XCUITest 不能从 app 外部 reset UserDefaults, 必须 launch 时带 arg
        // V6.70: 删 -uitest-reset-onboarding 处理 — OnboardingView 取消
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-all") {
            let domain = Bundle.main.bundleIdentifier ?? ""
            UserDefaults.standard.removePersistentDomain(forName: domain)
            NSLog("V6.22.10: reset UserDefaults domain=\(domain) for XCUITest")
        }

        // V6.64.2: didFinish 再调用一次无害；CrashReporter.install() 是进程内幂等。
        CrashReporter.install()

       NSApp.setActivationPolicy(.regular)
       NSApp.activate(ignoringOtherApps: true)

        // V6.XX: 减少动态效果——读取系统 accessibility 设置
        //   Animations 枚举检查 reduceMotionOverride 标志，开启时所有 token 返回 nil
        reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // V6.95.0: 保存 observer token, applicationWillTerminate removeObserver 释放
        //   之前裸 addObserver 永不释放, 进程退出时由 OS 兜底, 但 hot-reload/开发
        //   反复启停会累积闭包持有 (memory: distributed-notification-leak)
        accessibilityObserverToken = DistributedNotificationCenter.default().addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            // V6.166.34 (P0 Swift 6 actor 修复, 2026-07-07): closure 标 @MainActor in
            //   reduceMotionOverride 是 @MainActor isolated var
            //   之前 closure 无 @MainActor in, Swift 6 报 "Main actor-isolated var can not be mutated from a nonisolated context"
            //   修: 标 @MainActor in — closure body 跑在 @MainActor, 可改 main-actor isolated state
            //   行为兼容: closure 实际跑在 .main queue (addObserver queue: .main), 跟 @MainActor in 等价
            MainActor.assumeIsolated {
                reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }
        }

        // V3.7.1: 挂 NSWindowDelegate 到所有 window + 恢复 stored frame
        //   SwiftUI Scene 创建的 NSWindow 在 applicationDidFinishLaunching 之后
        //   用 DispatchQueue.main.async 延迟到下一个 runloop, 拿得到 NSApp.windows
        DispatchQueue.main.async { [weak self] in
            self?.attachToAllWindows()
        }
    }


    func applicationWillTerminate(_ notification: Notification) {
        // V6.95.0: 释放 DistributedNotificationCenter observer (匹配 addObserver)
        if let token = accessibilityObserverToken {
            DistributedNotificationCenter.default().removeObserver(token)
            accessibilityObserverToken = nil
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    func applicationShouldSaveApplicationState(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationShouldRestoreApplicationState(_ sender: NSApplication) -> Bool {
        return false
    }

    func application(_ application: NSApplication, shouldSaveApplicationState coder: NSCoder) -> Bool {
        return false
    }

    func application(_ application: NSApplication, shouldRestoreApplicationState coder: NSCoder) -> Bool {
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

    static func removeSavedApplicationState(bundleID: String) {
        let fileManager = FileManager.default
        let home = NSHomeDirectory()
        let expandedHome = ("~" as NSString).expandingTildeInPath
        let containerHome = "\(expandedHome)/Library/Containers/\(bundleID)/Data"
        let paths = [
            "\(home)/tmp/\(bundleID).savedState",
            "\(home)/Library/Saved Application State/\(bundleID).savedState",
            "\(expandedHome)/Library/Saved Application State/\(bundleID).savedState",
            "\(containerHome)/tmp/\(bundleID).savedState",
            "\(containerHome)/Library/Saved Application State/\(bundleID).savedState"
        ]

        for path in Set(paths) {
            try? fileManager.removeItem(atPath: path)
        }
    }

}
