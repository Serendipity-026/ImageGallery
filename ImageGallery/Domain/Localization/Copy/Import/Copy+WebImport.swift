//
//  Copy+WebImport.swift
//  ImageGallery
//
//  Copy for the Safari web-image import confirmation prompt.
//

import Foundation

extension Copy.Import {
    static let webPageConfirmTitle = String(localized: "webPageConfirmTitle", defaultValue: "保存网页")
    static let webPageConfirmMessage = String(
        localized: "webPageConfirmMessage",
        defaultValue: "保存“%@”及网页链接。确认后将尝试下载公开封面。"
    )
    static let webPageFallbackTitle = String(localized: "webPageFallbackTitle", defaultValue: "网页")
    static let webImportConfirmTitle = String(
        localized: "webImportConfirmTitle",
        defaultValue: "确认网页图片导入"
    )
    static let webImportConfirmMessage = String(
        localized: "webImportConfirmMessage",
        defaultValue: "来自 %@ 的图片请求保存到图库。确认后才会开始下载。"
    )
    static let webImportBatchConfirmMessage = String(
        localized: "webImportBatchConfirmMessage",
        defaultValue: "%lld 张来自 %@ 的图片请求保存到图库。确认后才会开始下载。"
    )
    static let webImportConfirmAction = String(
        localized: "webImportConfirmAction",
        defaultValue: "下载并导入"
    )
}
