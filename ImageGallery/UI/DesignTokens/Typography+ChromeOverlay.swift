//
//  Typography+ChromeOverlay.swift
//  DesignTokens
//
//  ImmersivePhotoView chrome 浮层专用字体 token.
//  包含 filename, close icon, chevron, index, island icon.
//

import SwiftUI

extension Typography {
    /// chrome 浮层文件名 (ImmersivePhotoView 顶部 filename preview)
    ///   Semantic body: the same 13pt regular size on macOS, but follows
    ///   Dynamic Type instead of freezing the user's text size.
    static let chromeFileName = Font.body

    /// chrome 浮层 close icon (ImmersivePhotoView 顶部 xmark)
    ///   12pt semibold — xmark 9pt 偏小, 12pt 是 Photos 真版 chrome close icon
    ///   semibold 视觉锤强, 跟 24pt hover 背景配 (LayoutMetrics.iconMd)
    static let chromeCloseIcon = Font.system(size: 12, weight: .semibold)

    /// chrome 浮层 chevron (ImmersivePhotoView 底部 prev/next 翻页)
    ///   14pt semibold — 跟 chrome 28pt hover 背景 (LayoutMetrics.iconLg) 配
    ///   12pt 偏小, 18pt 偏大, 14pt 是 macOS Photos 翻页 chevron 实际尺寸
    static let chromeChevron = Font.system(size: 14, weight: .semibold)

    /// chrome 浮层索引 (viewer 底部 '1 / 5' 计数、缩放反馈)
    ///   macOS Photos uses the system SF Pro body face, not a rounded design.
    ///   Semantic body keeps the 13pt semibold look at default text size while
    ///   honouring Dynamic Type; monospaced digits prevent width jitter on
    ///   page changes.
    static let chromeIndex = Font.body.weight(.semibold).monospacedDigit()

    /// chrome 浮层大岛 button icon (ImmersivePhotoView 56x56 浮岛 button)
    ///   18pt semibold — 跟 56x56 浮岛 (Photos 真版) 配
    ///   16pt 偏小, 20pt 偏大, 18pt 是 Photos 真版 56pt button icon 实际尺寸
    static let chromeIslandIcon = Font.system(size: 18, weight: .semibold)
}
