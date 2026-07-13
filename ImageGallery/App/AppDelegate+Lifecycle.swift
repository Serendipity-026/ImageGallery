//
//  AppDelegate+Lifecycle.swift
//  ImageGallery
//
//  AppDelegate lifecycle hooks.
//  Handles crash reporter installation, test reset flags, accessibility motion
//  state, window attachment, and app state restoration policy.
//

import AppKit
import SwiftData  // ModelConfiguration 用
import os  // NSLog

extension AppDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // 挂在 willFinish，保证 AppKit 启动期 NSException / SIGTRAP 也能落本地日志。
        CrashReporter.install()

        // 禁用 macOS window state restoration，避免 AppKit 还原旧 toolbar state 后
        // SwiftUI 再插入同 identifier 的 toolbar item 触发 assertion。
        if let bundleID = Bundle.main.bundleIdentifier {
            Self.removeSavedApplicationState(bundleID: bundleID)
        }
        UserDefaults.standard.set(false, forKey: "NSQuitAlwaysKeepsWindows")
        // 单 window 也在 AppDelegate+WindowFrame.swift attach(to:) 里设 isRestorable=false。

        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-store") {
            // 用 ModelConfiguration 默认 url，跟 ImageGalleryApp.init 同一路径。
            let config = ModelConfiguration()
            try? FileManager.default.removeItem(at: config.url)
            // 同步删除 WAL 文件，避免 SQLite lock 残留。
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("shm"))
            try? FileManager.default.removeItem(at: config.url.appendingPathExtension("wal"))
            NSLog("V6.94.0: reset SwiftData store at \(config.url) for XCUITest")
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // XCUITest launch arg 在 UserSettings init 前解析，用于从 app 内清 UserDefaults。
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-reset-all") {
            let domain = Bundle.main.bundleIdentifier ?? ""
            UserDefaults.standard.removePersistentDomain(forName: domain)
            NSLog("V6.22.10: reset UserDefaults domain=\(domain) for XCUITest")
        }

        // CrashReporter.install() 是进程内幂等。
        CrashReporter.install()

       NSApp.setActivationPolicy(.regular)
       NSApp.activate(ignoringOtherApps: true)

        // 减少动态效果：读取系统 accessibility 设置。
        reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        // 保存 observer token，applicationWillTerminate 时释放。
        accessibilityObserverToken = DistributedNotificationCenter.default().addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            // Observer queue 是 .main；用 MainActor.assumeIsolated 更新 main-actor state。
            MainActor.assumeIsolated {
                reduceMotionOverride = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            }
        }

        // SwiftUI Scene 创建的 NSWindow 在 applicationDidFinishLaunching 之后；
        // 延迟到下一个 runloop 再挂 NSWindowDelegate 并恢复 stored frame。
        DispatchQueue.main.async { [weak self] in
            self?.attachToAllWindows()
        }
    }


    func applicationWillTerminate(_ notification: Notification) {
        // 释放 DistributedNotificationCenter observer。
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
