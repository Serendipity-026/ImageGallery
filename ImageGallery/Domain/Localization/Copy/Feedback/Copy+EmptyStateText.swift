//
//  Copy+EmptyStateText.swift
//  ImageGallery
//
//  Empty state and retry copy.
//

import Foundation

extension Copy.Feedback {
    // MARK: - 空态 (含引导)
    static let emptyLibrary = String(localized: "emptyLibrary", defaultValue: "图库还是空的")
    static let emptyLibraryHint = String(localized: "emptyLibraryHint", defaultValue: "把图片拖到这里，或点击 ⌘O 导入")
    static let emptyRecycleBin = String(localized: "emptyRecycleBin", defaultValue: "最近删除为空")
    static let selectAPhoto = String(localized: "selectAPhoto", defaultValue: "选择一张图片")
    static let selectAPhotoHint = String(localized: "selectAPhotoHint", defaultValue: "← → 切换 · ⌘+点击 多选 · 拖动 框选")
    static let thumbnailLoadFailed = String(localized: "thumbnailLoadFailed", defaultValue: "加载失败")
    static let thumbnailRetry = String(localized: "thumbnailRetry", defaultValue: "重新加载")
    static let thumbnailRetryHelp = String(localized: "thumbnailRetryHelp", defaultValue: "点击重新加载此图片")
}
