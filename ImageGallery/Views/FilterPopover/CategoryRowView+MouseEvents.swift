//
//  CategoryRowView+MouseEvents.swift
//  ImageGallery
//
//  V6.163.1: 抽 鼠标事件 + Hover 检测 → 独立 file
//    - 鼠标事件 (11 行): mouseDown 触发 onTap + resetCursorRects 光标变 pointer
//    - Hover 检测 (24 行): updateTrackingAreas + mouseEntered/Exited 切 isHovered
//    - 跟 V6.141 范式一致: NSView 跨 file extension 抽业务 func 段
//      (override func 可以跨 file extension, 跟 V6.141.1-3 范式一致)
//    - 主 file 262 → 226 (-36 行, -14%)
//    - 业务 0 改动, override 跨 file 正常 (NSView 范式允许)
//

import AppKit

extension CategoryRowView {
    // MARK: - 鼠标事件

    /// V4.83.0: 整行点击触发 onTap——子 popover 打开逻辑由 coordinator 接管
    override func mouseDown(with event: NSEvent) {
        onTap?()
    }

    /// V4.83.0: 整行可点击——光标变 pointer
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }

    // MARK: - V5.9: Hover 检测

    /// V5.9: 注册 tracking area——mouseEntered/Exited 触发 isHovered 切换
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
    }}
