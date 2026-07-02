//
//  Typography+ChromeOverlay.swift
//  DesignTokens
//
//  V6.164.1: 从 Typography.swift 抽 chrome 浮层 5 token (L170-L197) 到独立 file.
//  业务边界: ImmersivePhotoView 浮层专用 (filename / close icon / chevron / index / island icon),
//  跟 main UI 字号体系区分, 跟 immersiveCount (44pt) / immersiveIndexMono (22pt) 同族.
//
//  V6.95.30 (polish P0-3 残部): 之前 6 处 .font(.system(size:N, weight:.X)) 字面量散落 chrome
//  polish plan P0-3 原文: '保留几个例外: ... token 未覆盖的, 加新 token'
//

import SwiftUI

extension Typography {
    /// chrome 浮层文件名 (ImmersivePhotoView 顶部 filename preview)
    ///   13pt regular — 跟 .body 同 size, 但 weight 明确 regular (避免 bold 误用)
    static let chromeFileName = Font.system(size: 13, weight: .regular)

    /// chrome 浮层 close icon (ImmersivePhotoView 顶部 xmark)
    ///   12pt semibold — xmark 9pt 偏小, 12pt 是 Photos 真版 chrome close icon
    ///   semibold 视觉锤强, 跟 24pt hover 背景配 (LayoutMetrics.iconMd)
    static let chromeCloseIcon = Font.system(size: 12, weight: .semibold)

    /// chrome 浮层 chevron (ImmersivePhotoView 底部 prev/next 翻页)
    ///   14pt semibold — 跟 chrome 28pt hover 背景 (LayoutMetrics.iconLg) 配
    ///   12pt 偏小, 18pt 偏大, 14pt 是 macOS Photos 翻页 chevron 实际尺寸
    static let chromeChevron = Font.system(size: 14, weight: .semibold)

    /// chrome 浮层索引 (ImmersivePhotoView '1 / 5' 计数)
    ///   13pt semibold + rounded + monospacedDigit — 翻页时数字宽度不抖
    ///   跟 immersiveIndexMono (22pt) / immersiveCount (44pt) 同族, 13pt 居中 (chrome 小号)
    static let chromeIndex = Font.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit()

    /// chrome 浮层大岛 button icon (ImmersivePhotoView 56x56 浮岛 button)
    ///   18pt semibold — 跟 56x56 浮岛 (Photos 真版) 配
    ///   16pt 偏小, 20pt 偏大, 18pt 是 Photos 真版 56pt button icon 实际尺寸
    static let chromeIslandIcon = Font.system(size: 18, weight: .semibold)
}
