//
//  ContentView+Gestures.swift
//  ImageGallery
//
//  ContentView gestures + 双击行为 (handlePhotoDoubleTap)
//  V6.96.43.1 (UI refactor): 从 ContentView.swift 抽出 — 1 抽 13 行 (1-indexed 194-206)
//
//  抽走段:
//   - V6.39.1 注释 (2 行, 双击行为背景)
//   - handlePhotoDoubleTap (11 行): switch settings.doubleClickAction 走 immersive 或 NSWorkspace.open
//
//  范式: 跟 V6.96.40 / V6.96.42 抽范式一致
//   - private func → func (跨 extension file internal, 跟 V6.96.33.2 navTick 范式一致)
//   - 0 业务逻辑改动 (双击行为 0 改)
//
//  V6.39.1: 双击行为 — 读 settings.doubleClickAction 决定走 immersive 或 NSWorkspace.open
//   默认 .immersive (跟 V6.39.0 之前完全兼容), 可选 .quickLook 让系统 Preview.app 打开
//

import SwiftUI

extension ContentView {
    // V6.39.1: 双击行为 — 读 settings.doubleClickAction 决定走 immersive 或 NSWorkspace.open (QuickLook via Preview.app)
    //   默认 .immersive (跟 V6.39.0 之前完全兼容), 可选 .quickLook 让系统 Preview.app 打开
    func handlePhotoDoubleTap(_ photo: Photo) {
        // V6.216: doubleClickAction 字段类型是 String (raw value), switch 前先 cast 成 DoubleClickAction
        //   之前 V6.215 改 appDoubleClickAction → doubleClickAction 后, swiftc 报
        //   'Reference to member immersive cannot be resolved without a contextual type'
        guard let action = DoubleClickAction(rawValue: settings.doubleClickAction) else { return }
        switch action {
        case .immersive:
            model.grid.enterImmersive(photo)
        case .quickLook:
            // V6.39.1: NSWorkspace.open 在系统默认 app (Preview.app) 打开 — 简单可靠
            //   跟 macOS Finder 空格 Quick Look 行为一致 (Finder 用 QLPreviewPanel, app 跨进程时 Preview.app)
            //   关闭 Preview.app 自动回到 app
            NSWorkspace.shared.open(photo.fileURL)
        }
    }
}
