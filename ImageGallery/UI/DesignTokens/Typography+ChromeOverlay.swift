//
//  Typography+ChromeOverlay.swift
//  DesignTokens
//
//  ImmersivePhotoView chrome 浮层专用字体 token.
//

import SwiftUI

extension Typography {
    /// chrome 浮层索引 (viewer 底部 '1 / 5' 计数、缩放反馈)
    ///   macOS Photos uses the system SF Pro body face, not a rounded design.
    ///   Semantic body keeps the 13pt semibold look at default text size while
    ///   honouring Dynamic Type; monospaced digits prevent width jitter on
    ///   page changes.
    static let chromeIndex = Font.body.weight(.semibold).monospacedDigit()
}
