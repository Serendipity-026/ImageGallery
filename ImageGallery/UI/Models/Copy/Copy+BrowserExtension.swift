//
//  Copy+BrowserExtension.swift
//  ImageGallery
//
//  Copy for the Browser settings category: Safari extension state, and the
//  Chromium folder hand-off.
//

import Foundation

extension Copy {
    // MARK: - 分类
    static let settingsCategoryBrowser = String(
        localized: "settingsCategoryBrowser",
        defaultValue: "浏览器"
    )
    static let settingsCategoryBrowserSubtitle = String(
        localized: "settingsCategoryBrowserSubtitle",
        defaultValue: "把网页里的图片直接收进图库"
    )

    // MARK: - Safari
    static let settingsGroupSafariIntegration = String(
        localized: "settingsGroupSafariIntegration",
        defaultValue: "Safari"
    )
    static let settingsBrowserSafariTitle = String(
        localized: "settingsBrowserSafariTitle",
        defaultValue: "Safari 扩展"
    )
    static let settingsBrowserSafariDescription = String(
        localized: "settingsBrowserSafariDescription",
        defaultValue: "尚未启用。开启后浏览网页时可以从工具栏选取图片，保存到图库。"
    )
    static let settingsBrowserSafariEnabledDescription = String(
        localized: "settingsBrowserSafariEnabledDescription",
        defaultValue: "已启用。浏览网页时可以从工具栏选取图片，保存到图库。"
    )
    static let settingsBrowserSafariUnknownDescription = String(
        localized: "settingsBrowserSafariUnknownDescription",
        defaultValue: "无法读取 Safari 的扩展状态，可在 Safari 设置的“扩展”面板中确认。"
    )
    static let settingsBrowserSafariStatusEnabled = String(
        localized: "settingsBrowserSafariStatusEnabled",
        defaultValue: "已启用"
    )
    static let settingsBrowserSafariStatusDisabled = String(
        localized: "settingsBrowserSafariStatusDisabled",
        defaultValue: "未启用"
    )
    static let settingsBrowserSafariStatusUnknown = String(
        localized: "settingsBrowserSafariStatusUnknown",
        defaultValue: "状态未知"
    )
    static let settingsBrowserSafariEnableAction = String(
        localized: "settingsBrowserSafariEnableAction",
        defaultValue: "在 Safari 中启用"
    )
    static let settingsBrowserSafariManageAction = String(
        localized: "settingsBrowserSafariManageAction",
        defaultValue: "打开 Safari 设置"
    )
    static let settingsBrowserSafariManualNotice = String(
        localized: "settingsBrowserSafariManualNotice",
        defaultValue: "Safari 要求由你本人确认启用扩展，ImageGallery 不能代为打开这个开关。"
    )
    static let settingsBrowserSafariOpenFailed = String(
        localized: "settingsBrowserSafariOpenFailed",
        defaultValue: "无法自动打开 Safari 设置，请在 Safari 的“设置 > 扩展”中启用 ImageGallery。"
    )

    // MARK: - Chromium
    static let settingsGroupChromiumIntegration = String(
        localized: "settingsGroupChromiumIntegration",
        defaultValue: "Chrome、Edge 与 Brave"
    )
    static let settingsBrowserChromiumFolderTitle = String(
        localized: "settingsBrowserChromiumFolderTitle",
        defaultValue: "扩展文件夹"
    )
    static let settingsBrowserChromiumFolderDescription = String(
        localized: "settingsBrowserChromiumFolderDescription",
        defaultValue: "在扩展页面开启“开发者模式”，选择“加载已解压的扩展程序”，指向上面“复制路径”得到的上一级目录中的“Chrome”文件夹。"
    )
    static let settingsBrowserChromiumRevealAction = String(
        localized: "settingsBrowserChromiumRevealAction",
        defaultValue: "在 Finder 中显示"
    )
    static let settingsBrowserChromiumCopyPathAction = String(
        localized: "settingsBrowserChromiumCopyPathAction",
        defaultValue: "复制路径"
    )
    static let settingsBrowserChromiumOpenAction = String(
        localized: "settingsBrowserChromiumOpenAction",
        defaultValue: "打开扩展页面"
    )
    static let settingsBrowserChromiumPathCopied = String(
        localized: "settingsBrowserChromiumPathCopied",
        defaultValue: "已复制上一级路径，请在浏览器的选择窗口中选中其中的“%@”文件夹。"
    )
    static let settingsBrowserChromiumMissingFolder = String(
        localized: "settingsBrowserChromiumMissingFolder",
        defaultValue: "当前构建未内置 Chromium 扩展文件夹，无法从这里加载。"
    )
    static let settingsBrowserChromiumOpenFailed = String(
        localized: "settingsBrowserChromiumOpenFailed",
        defaultValue: "无法自动打开扩展页面，请在地址栏输入 chrome://extensions。"
    )
    static let settingsBrowserChromiumNoBrowser = String(
        localized: "settingsBrowserChromiumNoBrowser",
        defaultValue: "未检测到 Chrome、Edge 或 Brave。安装其中之一后，这里会显示对应的入口。"
    )
    static let settingsBrowserChromiumHostNotice = String(
        localized: "settingsBrowserChromiumHostNotice",
        defaultValue: "Chromium 浏览器还需要原生消息宿主才能把图片交给 ImageGallery；宿主不会随 App 自动安装。"
    )
}
