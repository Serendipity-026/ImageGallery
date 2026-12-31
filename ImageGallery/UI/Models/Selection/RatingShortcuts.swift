//
//  RatingShortcuts.swift
//  ImageGallery
//
//  ⌘0-⌘5 评分快捷键的路由表。
//  Image menu Commands 用此表生成 6 个可发现的评分命令。
//  使用 SwiftUI 的 KeyEquivalent + EventModifiers，避免引入 NSEvent 转换。
//

import SwiftUI

enum RatingShortcuts {
    /// ⌘0 清除评分 + ⌘1-⌘5 设为 N 星（仿 macOS Photos 标准）
    static let routes: [(key: KeyEquivalent, modifiers: EventModifiers, rating: Int)] = [
        (KeyEquivalent("1"), .command, 1),
        (KeyEquivalent("2"), .command, 2),
        (KeyEquivalent("3"), .command, 3),
        (KeyEquivalent("4"), .command, 4),
        (KeyEquivalent("5"), .command, 5),
        (KeyEquivalent("0"), .command, 0)
    ]
}

/// Zoom shortcuts kept beside rating routes so command-key collisions are
/// testable. Fit adds Option because ⌘0 belongs to Clear Rating.
enum ZoomShortcuts {
    static let zoomIn = (key: KeyEquivalent("+"), modifiers: EventModifiers.command)
    static let zoomOut = (key: KeyEquivalent("-"), modifiers: EventModifiers.command)
    static let fit = (key: KeyEquivalent("0"), modifiers: EventModifiers([.command, .option]))
    static let routes = [zoomIn, zoomOut, fit]
}
