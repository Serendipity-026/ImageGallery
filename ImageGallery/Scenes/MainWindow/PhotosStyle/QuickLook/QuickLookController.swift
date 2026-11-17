//
//  QuickLookController.swift
//  ImageGallery
//
//  空格键快速预览桥接：把一组照片 URL 交给系统的 Quick Look 面板，
//  对齐 Finder / Photos 的「空格预览、回车完整打开」分层。
//

import AppKit
import Quartz

/// 统一管理全局共享的 `QLPreviewPanel`。网格（AppKit）与列表（SwiftUI）
/// 两个浏览面共用同一个控制器，保证面板生命周期与预览内容一致。
@MainActor
final class QuickLookController: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = QuickLookController()

    private var items: [QuickLookItem] = []
    private var currentIndex = 0

    private override init() {
        super.init()
    }

    /// 展示 Quick Look。传入有序的照片文件 URL 与起始索引（0-based）。
    /// 面板已可见时直接刷新内容，让空格键的再次触发不必先关闭再打开。
    func present(fileURLs: [URL], at index: Int) {
        guard !fileURLs.isEmpty else { return }
        items = fileURLs.map(QuickLookItem.init(fileURL:))
        currentIndex = min(max(0, index), items.count - 1)
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = self
        panel.delegate = self
        // 点击主窗口即关闭面板，与 Finder 的 Quick Look 行为一致。
        panel.becomesKeyOnlyIfNeeded = true
        panel.currentPreviewItemIndex = currentIndex
        panel.reloadData()
        panel.makeKeyAndOrderFront(nil)
    }

    /// 面板可见时关闭它；否则无操作。供「再按空格关闭」的调用方兜底。
    func dismissIfVisible() {
        guard let panel = QLPreviewPanel.shared(), panel.isVisible else { return }
        panel.orderOut(nil)
    }

    var isVisible: Bool {
        QLPreviewPanel.shared()?.isVisible == true
    }

    // MARK: - QLPreviewPanelDataSource

    func numberOfPreviewItems(in panel: QLPreviewPanel) -> Int {
        items.count
    }

    func previewPanel(_ panel: QLPreviewPanel, previewItemAt index: Int) -> QLPreviewItem {
        // `present` 保证 `items` 非空，系统只会在 [0, count) 内查询。
        items[index]
    }

    // MARK: - QLPreviewPanelDelegate

    func previewPanel(_ panel: QLPreviewPanel, handle event: NSEvent) -> Bool {
        // 交还系统默认处理：空格开关、方向键切换预览项、Esc 关闭。
        false
    }
}

/// 单个预览项。`QLPreviewItem` 用 `previewItemTitle` 填充面板标题，
/// 显示真实文件名而非裸路径。
final class QuickLookItem: NSObject, QLPreviewItem {
    private let url: URL

    var previewItemURL: URL! { url }
    var previewItemTitle: String! { url.lastPathComponent }

    init(fileURL: URL) {
        url = fileURL
        super.init()
    }
}
