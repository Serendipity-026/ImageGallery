//
//  Visual+WindowChrome.swift
//  DesignTokens
//
//  V6.154.1: 抽 enum WindowChrome → 独立 file
//    - 窗口 chrome token: titlebar height / top inset / nav button padding
//    - 跟 V6.144 Copy 范式一致: 纯顶层 enum 整块抽到独立 file
//    - 主 file Visual.swift 282 → 274 (-8 行, -3%)
//    - 业务 0 改动, 引用方 WindowChrome.topInset / WindowChrome.navButtonPadding 不变
//

import SwiftUI

// MARK: - V4.0.0 NEW: 窗口 chrome token

enum WindowChrome {
    /// V6.97.0 test-fix: 补 static let (PopoverStyleTokensTests L126 引用)
    static let topInset: CGFloat = 0
    /// V6.97.0 test-fix: 补 static let (L127 引用)
    static let navButtonPadding: CGFloat = 12
}
