//
//  FontScale+DynamicType.swift
//  ImageGallery
//
//  SwiftUI DynamicTypeSize mapping for the font size preference. The persisted
//  enum lives in Domain/Preferences; only the DynamicTypeSize mapping needs
//  SwiftUI.
//

import SwiftUI

extension FontScale {
    /// SwiftUI DynamicTypeSize — 用于 .environment(\.dynamicTypeSize, ...)
    ///   4 档映射到 DynamicTypeSize 5 档中的 4 个 (medium 是默认)
    ///   compact → .small (小 1 档)
    ///   default → .medium (系统默认)
    ///   relaxed → .large (大 1 档)
    ///   large → .xLarge (大 2 档)
    var dynamicTypeSize: DynamicTypeSize {
        switch self {
        case .compact: return .small
        case .default: return .medium
        case .relaxed: return .large
        case .large:   return .xLarge
        // Unknown future values fall back to the system default size.
        @unknown default: return .medium
        }
    }
}
