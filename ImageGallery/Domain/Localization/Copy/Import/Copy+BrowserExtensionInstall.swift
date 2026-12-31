//
//  Copy+BrowserExtensionInstall.swift
//  ImageGallery
//
//  Copy for the browser-extension install flow: step titles, the states a step
//  can be in, the grant panel, and the closing result line.
//

import Foundation

extension Copy.Import {
    // MARK: - 安装面板
    static let settingsBrowserInstallTitle = String(
        localized: "settingsBrowserInstallTitle",
        defaultValue: "安装浏览器插件"
    )
    static let settingsBrowserInstallIntro = String(
        localized: "settingsBrowserInstallIntro",
        defaultValue: "能自动完成的步骤会直接执行；系统强制要求由你确认的地方会单独标出来。"
    )
    static let settingsBrowserInstallCloseAction = String(
        localized: "settingsBrowserInstallCloseAction",
        defaultValue: "完成"
    )
    static let settingsBrowserInstallRetryAction = String(
        localized: "settingsBrowserInstallRetryAction",
        defaultValue: "重试"
    )
    static let settingsBrowserInstallRevealAction = String(
        localized: "settingsBrowserInstallRevealAction",
        defaultValue: "在 Finder 中显示"
    )

    // MARK: - 步骤状态
    static let settingsBrowserInstallStateRunning = String(
        localized: "settingsBrowserInstallStateRunning",
        defaultValue: "处理中"
    )
    static let settingsBrowserInstallStateDone = String(
        localized: "settingsBrowserInstallStateDone",
        defaultValue: "已完成"
    )
    static let settingsBrowserInstallStateNeedsUser = String(
        localized: "settingsBrowserInstallStateNeedsUser",
        defaultValue: "需要你操作"
    )
    /// Shown for the frame or two between the sheet opening and the first
    /// probe answering; claiming "needs you" there would be a lie.
    static let settingsBrowserInstallStatePending = String(
        localized: "settingsBrowserInstallStatePending",
        defaultValue: "等待检查"
    )
    static let settingsBrowserInstallStateFailed = String(
        localized: "settingsBrowserInstallStateFailed",
        defaultValue: "未完成"
    )

    // MARK: - 扩展文件
    static let settingsBrowserInstallStepBundle = String(
        localized: "settingsBrowserInstallStepBundle",
        defaultValue: "扩展文件"
    )
    static let settingsBrowserInstallBundleReady = String(
        localized: "settingsBrowserInstallBundleReady",
        defaultValue: "已内置于 ImageGallery，无需单独下载。"
    )
    static let settingsBrowserInstallMissingExtension = String(
        localized: "settingsBrowserInstallMissingExtension",
        defaultValue: "当前构建未包含 Chromium 扩展文件。"
    )
    static let settingsBrowserInstallMissingSafariExtension = String(
        localized: "settingsBrowserInstallMissingSafariExtension",
        defaultValue: "当前构建未包含 Safari 扩展组件。"
    )
    static let settingsBrowserInstallMissingHost = String(
        localized: "settingsBrowserInstallMissingHost",
        defaultValue: "当前构建未包含原生消息宿主，无法登记。"
    )

    // MARK: - 原生宿主
    static let settingsBrowserInstallStepRegisterHost = String(
        localized: "settingsBrowserInstallStepRegisterHost",
        defaultValue: "登记原生消息宿主"
    )
    static let settingsBrowserInstallHostMissing = String(
        localized: "settingsBrowserInstallHostMissing",
        defaultValue: "尚未登记。登记后浏览器才能把选中的图片交进来。"
    )
    static let settingsBrowserInstallHostOutdated = String(
        localized: "settingsBrowserInstallHostOutdated",
        defaultValue: "已登记的宿主与当前 App 或浏览器中加载的扩展不再匹配（App 被移动、重建，或扩展换了加载位置）。重新登记即可修复。"
    )
    static let settingsBrowserInstallHostReidentified = String(
        localized: "settingsBrowserInstallHostReidentified",
        defaultValue: "浏览器中的扩展身份已变化（App 更新或移动后重新加载过扩展），现有登记对不上。请先到扩展页面点一次“重新加载”，再回到这里登记。"
    )
    static let settingsBrowserInstallHostNeedsGrant = String(
        localized: "settingsBrowserInstallHostNeedsGrant",
        defaultValue: "之前的文件夹授权已失效，需要重新选择一次。"
    )
    static let settingsBrowserInstallHostDoneShort = String(
        localized: "settingsBrowserInstallHostDoneShort",
        defaultValue: "已登记。"
    )
    static let settingsBrowserInstallHostDone = String(
        localized: "settingsBrowserInstallHostDone",
        defaultValue: "已写入宿主清单 %@。"
    )
    static let settingsBrowserInstallHostCancelled = String(
        localized: "settingsBrowserInstallHostCancelled",
        defaultValue: "已取消授权，宿主仍未登记。"
    )
    static let settingsBrowserInstallRegisterAction = String(
        localized: "settingsBrowserInstallRegisterAction",
        defaultValue: "授权并登记"
    )
    static let settingsBrowserInstallRegrantAction = String(
        localized: "settingsBrowserInstallRegrantAction",
        defaultValue: "重新授权"
    )
    static let settingsBrowserInstallGrantMessage = String(
        localized: "settingsBrowserInstallGrantMessage",
        defaultValue: "请在窗口中选中“%@”文件夹，再点“授权”。系统只要求授权一次，之后 ImageGallery 才能在这里登记原生消息宿主。"
    )
    static let settingsBrowserInstallGrantAction = String(
        localized: "settingsBrowserInstallGrantAction",
        defaultValue: "授权"
    )
    static let settingsBrowserInstallWrongFolder = String(
        localized: "settingsBrowserInstallWrongFolder",
        defaultValue: "选中的不是浏览器的数据文件夹。请选择“%@”。"
    )
    static let settingsBrowserInstallWriteFailed = String(
        localized: "settingsBrowserInstallWriteFailed",
        defaultValue: "无法写入宿主清单：%@。请确认该文件夹可写，或重新授权。"
    )

    // MARK: - 加载扩展
    static let settingsBrowserInstallStepLoad = String(
        localized: "settingsBrowserInstallStepLoad",
        defaultValue: "在浏览器中加载扩展"
    )
    static let settingsBrowserInstallLoadDetail = String(
        localized: "settingsBrowserInstallLoadDetail",
        defaultValue: "浏览器只允许你本人加载扩展：打开扩展页面，开启“开发者模式”，点“加载已解压的扩展程序”，粘贴已复制的上一级路径，再选中其中的“%@”文件夹。"
    )
    static let settingsBrowserInstallLoadAction = String(
        localized: "settingsBrowserInstallLoadAction",
        defaultValue: "打开扩展页面"
    )
    static let settingsBrowserInstallPathCopiedDetail = String(
        localized: "settingsBrowserInstallPathCopiedDetail",
        defaultValue: "已复制上一级路径：%@。在浏览器的选择窗口中选中其中的扩展文件夹即可。"
    )
    static let settingsBrowserInstallReloadHint = String(
        localized: "settingsBrowserInstallReloadHint",
        defaultValue: "宿主已登记。如果扩展此前已经加载过，请重启 %@ 一次，让它读到新的宿主清单。"
    )

    // MARK: - Safari 启用
    static let settingsBrowserInstallStepEnable = String(
        localized: "settingsBrowserInstallStepEnable",
        defaultValue: "在 Safari 中启用"
    )
    static let settingsBrowserInstallEnableDetail = String(
        localized: "settingsBrowserInstallEnableDetail",
        defaultValue: "打开 Safari 设置，在“扩展”中勾选“ImageGallery 网页收集”，然后返回这里。"
    )
    static let settingsBrowserInstallEnableDone = String(
        localized: "settingsBrowserInstallEnableDone",
        defaultValue: "已启用。"
    )
    static let settingsBrowserInstallEnableAction = String(
        localized: "settingsBrowserInstallEnableAction",
        defaultValue: "打开 Safari 设置"
    )

    // MARK: - 结果
    static let settingsBrowserInstallResultComplete = String(
        localized: "settingsBrowserInstallResultComplete",
        defaultValue: "安装完成，可以开始收集网页图片。"
    )
    static let settingsBrowserInstallResultPending = String(
        localized: "settingsBrowserInstallResultPending",
        defaultValue: "还有 %ld 个步骤需要你操作。"
    )
    static let settingsBrowserInstallResultChecking = String(
        localized: "settingsBrowserInstallResultChecking",
        defaultValue: "正在检查各项状态…"
    )
    static let settingsBrowserInstallResultFailed = String(
        localized: "settingsBrowserInstallResultFailed",
        defaultValue: "有步骤未能完成，原因见上方各步骤。"
    )

    // MARK: - 设置页入口
    static let settingsBrowserInstallEntryAction = String(
        localized: "settingsBrowserInstallEntryAction",
        defaultValue: "安装指引"
    )
    static let settingsBrowserInstalledBadge = String(
        localized: "settingsBrowserInstalledBadge",
        defaultValue: "已安装"
    )
    static let settingsBrowserNeedsAttentionBadge = String(
        localized: "settingsBrowserNeedsAttentionBadge",
        defaultValue: "待完成"
    )
}
