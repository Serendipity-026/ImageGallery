//
//  AppDelegate+WindowFrame.swift
//  ImageGallery
//
//  V6.142 (UI refactor 5/?): AppDelegate window frame 段抽 3 file 之二
//  原位置 ImageGalleryApp.swift L49-54 (4 static let) + L118-173 (3 attach funcs) + L189-205 (3 window funcs)
//  6 funcs: attachToAllWindows / attach / applyStoredFrameIfAny / windowDidResize / windowDidMove / saveFrame
//  4 static let: sizeWKey / sizeHKey / posXKey / posYKey (UserDefaults 持久化 4 key)
//  V3.7.1: NSWindow frame 持久化 (size + origin), 跨 app 重启恢复
//  跟 V6.128 抽 8 extension 到 BodyModifiers.swift / V6.141 抽 3 sheet extension 范式一致
//

import AppKit

extension AppDelegate {

    // MARK: - V3.7.1: frame 持久化 4 个 key
    // V3.7.1: frame 持久化 4 个 key
    // V6.95.1 (audit C22): 改走 UserDefaultsKeys 集中常量, 改 key 字符串只改一处
    private static let sizeWKey = UserDefaultsKeys.windowSizeWidth
    private static let sizeHKey = UserDefaultsKeys.windowSizeHeight
    private static let posXKey = UserDefaultsKeys.windowPosX
    private static let posYKey = UserDefaultsKeys.windowPosY

    // MARK: - V3.7.1: NSWindowDelegate — 启动时 attach + 恢复 stored frame
    func attachToAllWindows() {
        for window in NSApp.windows {
            attach(to: window)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { return }
            for window in NSApp.windows {
                self.attach(to: window)
            }
        }
    }

    func attach(to window: NSWindow) {
        // V6.461 (P0, 2026-07-08): 关 window restoration (isRestorable=false)
        window.isRestorable = false
        window.restorationClass = nil
        window.toolbar?.autosavesConfiguration = false

        // 防止重复挂同一个 delegate (避免循环)
        if window.delegate !== self {
            window.delegate = self
            // 应用 stored frame (启动恢复)
            applyStoredFrameIfAny(to: window)
        }
    }

    func applyStoredFrameIfAny(to window: NSWindow) {
        let defaults = UserDefaults.standard
        // 4 个 key 都要有才认为 stored frame 有效 (避免用 defaultSize 数据意外恢复)
        guard let w = defaults.object(forKey: Self.sizeWKey) as? Double,
              let h = defaults.object(forKey: Self.sizeHKey) as? Double,
              let x = defaults.object(forKey: Self.posXKey) as? Double,
              let y = defaults.object(forKey: Self.posYKey) as? Double else {
            return
        }
        let frame = NSRect(x: x, y: y, width: w, height: h)

        // 验证 frame 合理:遍历所有屏幕(外接屏 + 主屏),任一屏 visible ≥ 30% 才恢复
        //   之前只验 NSScreen.main —— 外接显示器拔掉后,frame 落在已消失的屏幕上
        //   主屏可见性 0,被误判"不可见"丢弃 → 用户感觉窗口"消失"
        let visibleRatio: CGFloat = 0.3
        let isVisibleOnAnyScreen = NSScreen.screens.contains { screen in
            let intersection = frame.intersection(screen.visibleFrame)
            // 至少 30% 面积在屏幕 visible 区域 (macOS 可见 frame 排除 Dock/menu bar)
            guard intersection.width > 0, intersection.height > 0 else { return false }
            let visibleArea = intersection.width * intersection.height
            let frameArea = frame.width * frame.height
            return frameArea > 0 && visibleArea / frameArea >= visibleRatio
        }

        if isVisibleOnAnyScreen {
            window.setFrame(frame, display: true)
        } else {
            // 兜底:frame 几乎完全在所有屏幕外(常见于外接显示器切换)
            //   保留用户偏好尺寸,居中到主屏,避免窗口"消失"
            let primaryVisible = NSScreen.main?.visibleFrame ?? .zero
            let safeOrigin = NSPoint(
                x: primaryVisible.midX - frame.width / 2,
                y: primaryVisible.midY - frame.height / 2
            )
            let safeOriginClamped = NSPoint(
                x: max(primaryVisible.minX, min(safeOrigin.x, primaryVisible.maxX - frame.width)),
                y: max(primaryVisible.minY, min(safeOrigin.y, primaryVisible.maxY - frame.height))
            )
            let safeFrame = NSRect(origin: safeOriginClamped, size: frame.size)
            window.setFrame(safeFrame, display: true)
        }
    }

    // MARK: - V3.7.1: NSWindowDelegate — 监听 window 变化 + 写 UserDefaults
    func windowDidResize(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    func windowDidMove(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    private func saveFrame(from window: NSWindow?) {
        guard let window else { return }
        let frame = window.frame
        let defaults = UserDefaults.standard
        defaults.set(frame.size.width, forKey: Self.sizeWKey)
        defaults.set(frame.size.height, forKey: Self.sizeHKey)
        defaults.set(frame.origin.x, forKey: Self.posXKey)
        defaults.set(frame.origin.y, forKey: Self.posYKey)
    }
}
