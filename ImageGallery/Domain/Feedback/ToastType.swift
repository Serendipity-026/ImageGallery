//
//  ToastType.swift
//  ImageGallery
//
//  Severity vocabulary for transient feedback. Icons are shared names from
//  Domain; colors and surface tones are UI-layer mappings
//  (ToastType+Presentation.swift).
//

import Foundation

/// 提示条类型：信息、成功、错误、警告。
nonisolated enum ToastType {
    case info
    case success
    case error
    case warning   // 橙色 (例: "复制 0 张图片" / "导出文件已存在")

    var icon: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .error: return IconNames.exclamationmarkTriangleFill
        case .warning: return "exclamationmark.circle.fill"
        // Unknown future values fall back to the most visible icon.
        @unknown default: return IconNames.exclamationmarkTriangleFill
        }
    }
}
