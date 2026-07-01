//
//  GridViewModel+Properties.swift
//  ImageGallery
//
//  V6.120.1: 抽 Grid 业务 property + 工具方法到独立 file
//    - selection / searchText: 核心 UI 状态
//    - thumbnailSize / sortOption: settings 镜像 wrapper
//    - showingBatchDeleteConfirm / showingBatchRenameSheet / showingMarkupSheet / sharingURLs:
//      Sheet/picker 显示状态
//    - lastShareRequestTime / speechSynthesizer: @ObservationIgnored 实例状态
//    - shouldThrottleShareRequest: ⌘⇧S 0.3s throttle 工具
//    - showingNewSmartFolderSheet / pendingSmartFolderFilter / showingEmptyTrashConfirm
//      / showingNewFolderAlert / newFolderName: 智能文件夹 + 文件夹创建 + 回收站清空 UI 状态
//    - immersivePhoto / immersiveIndex / scrollAnchorPhotoID: 沉浸式视图状态
//    跟 audit C11 ContentView 抽 +Properties 同范式 (V6.96.43.2) — 跨 file extension
//    0 access control 调整, 行为 0 改
//
//  关联字段 (主 file):
//    - settings.thumbnailSize / settings.sortOption (UserSettings)
//    - core?.sidebarSelection (ContentViewModel)
//    - main file L117 @Query 缓存 (allPhotos/folders/allTags/smartFoldersCache) 留主 file
//    - main file L126 Sidebar 派生 flag 留主 file
//

import Foundation
import SwiftUI
import AVFoundation

extension GridViewModel {
    var selection = SelectionState()
    var searchText = ""
    /// V6.79: 简化 thumbnailSize — 直接读 settings.thumbnailSize (无 live 中间层)
    ///   - toolbar slider 改 settings.thumbnailSize (持久化)
    ///   - Settings slider 删 (toolbar 接管)
    ///   - ⌘0 resetThumbnailSize() 设回默认 200 (跟 resetThumbnailSize 函数实现对应)
    /// V6.14.8 历史: 拆 stored + live 双层. V6.79 删 live 中间层 — toolbar slider 改 stored
    ///   (跟 Settings 一致), 双层冗余消除
    var thumbnailSize: CGFloat {
        get { CGFloat(settings.thumbnailSize) }
        set { settings.thumbnailSize = Double(newValue) }
    }
    /// V5.59-2: sortOption 改为 computed 绑 settings.sortOption
    var sortOption: SortOption {
        get { SortOption(rawValue: settings.sortOption) ?? .filenameAsc }
        set { settings.sortOption = newValue.rawValue }
    }
    var showingBatchDeleteConfirm = false
    /// P4.2: 批量重命名 sheet — mini toolbar "重命名" 按钮 / File 菜单 ⌘⇧R 触发
    var showingBatchRenameSheet = false
    /// V6.94.1: Markup (PencilKit 标注) sheet — Edit menu ⌘M / context menu "标注..." 触发
    ///   弹 MarkupSheet (PKCanvasView + 工具栏), 保存时 → MarkupService.applyMarkup
    ///   P0 #3 Markup feature
    var showingMarkupSheet = false
    /// V6.19.0 (P0 #1): 分享 picker — File 菜单 ⌘⇧S / NSSharingServicePicker host
    ///   nil = picker hidden, 非空 = sheet 显示并弹 NSSharingServicePicker (AirDrop/Messages/Mail)
    var sharingURLs: [URL]?

    // V6.20.3 (code audit fix #15): share request throttle — 0.3s 内重复 ⌘⇧S 忽略
    @ObservationIgnored private var lastShareRequestTime: Date?
    /// V6.20.2 (code audit fix #4): stable AVSpeechSynthesizer instance — 跨多次 speak() 复用
    @ObservationIgnored let speechSynthesizer = AVSpeechSynthesizer()

    func shouldThrottleShareRequest() -> Bool {
        let now = Date()
        if let last = lastShareRequestTime, now.timeIntervalSince(last) < 0.3 {
            return true  // throttle
        }
        lastShareRequestTime = now
        return false
    }
    /// P4.1.1: 智能文件夹创建 sheet — sidebar Library section header "+" 触发
    var showingNewSmartFolderSheet = false
    /// P4.1.1: sheet 打开时快照当前 filter — 避免 sheet 打开后用户改 toolbar filter 干扰预览
    var pendingSmartFolderFilter: FilterState? = nil
    var showingEmptyTrashConfirm = false
    var showingNewFolderAlert = false
    var newFolderName = ""
    var immersivePhoto: Photo? = nil
    var immersiveIndex: Int = 0
    var scrollAnchorPhotoID: String? = nil
}
