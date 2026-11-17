//
//  AppDelegate+Lifecycle.swift
//  ImageGallery
//
//  AppDelegate lifecycle hooks.
//  Handles crash reporter installation, test reset flags, accessibility motion
//  state, window attachment, and app state restoration policy.
//

import AppKit
import os  // NSLog

extension AppDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        // 挂在 willFinish，保证 AppKit 启动期 NSException / SIGTRAP 也能落本地日志。
        CrashReporter.install()

        // Never delete or override macOS saved application state during launch.
        // The primary SwiftUI scene follows the user's system restoration policy.
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // CrashReporter.install() 是进程内幂等。
        CrashReporter.install()

       NSApp.setActivationPolicy(.regular)
       NSApp.activate(ignoringOtherApps: true)

        // Both production and UI verification use the same resolved state. Test
        // overrides are accepted only inside the isolated Debug UI-test launch.
        refreshAccessibilityDisplayPreferences()
        // 保存 observer token，applicationWillTerminate 时释放。
        accessibilityObserverToken = DistributedNotificationCenter.default().addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil,
            queue: .main
        ) { _ in
            // Observer queue 是 .main；用 MainActor.assumeIsolated 更新 main-actor state。
            MainActor.assumeIsolated {
                self.refreshAccessibilityDisplayPreferences()
            }
        }

        // Debug-only UI-test gesture bridge (see UITestMarqueeBridge.swift).
        #if DEBUG
        UITestMarqueeBridge.installIfNeeded()
        #endif

    }

    func refreshAccessibilityDisplayPreferences(
        systemReduceMotion: Bool = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
        systemIncreaseContrast: Bool = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
        notificationCenter: NotificationCenter = .default
    ) {
        reduceMotionOverride = AccessibilityDisplayPreferencePolicy.resolved(
            systemValue: systemReduceMotion,
            uiTestOverride: AppRuntimeEnvironment.uiTestReduceMotionOverride()
        )
        increaseContrastOverride = AccessibilityDisplayPreferencePolicy.resolved(
            systemValue: systemIncreaseContrast,
            uiTestOverride: AppRuntimeEnvironment.uiTestIncreaseContrastOverride()
        )
        notificationCenter.post(name: .imageGalleryAccessibilityDisplayPreferencesDidChange, object: nil)
    }


    func applicationWillTerminate(_ notification: Notification) {
        PerformanceMetricsRecorder.shared.flush()

        // 释放 DistributedNotificationCenter observer。
        if let token = accessibilityObserverToken {
            DistributedNotificationCenter.default().removeObserver(token)
            accessibilityObserverToken = nil
        }

        #if DEBUG
        UITestMarqueeBridge.teardown()
        #endif

        // UI-test storage is a validated UUID child of an app-owned directory.
        // The test runner cannot access this sandbox, so the target app cleans
        // it up on normal termination instead.
        if AppRuntimeEnvironment.isUITesting(),
           let testStorageRoot = AppRuntimeEnvironment.storageRoot() {
            try? FileManager.default.removeItem(at: testStorageRoot)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        reopenMainWindowIfNeeded(hasVisibleWindows: flag)
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        return true
    }

}
