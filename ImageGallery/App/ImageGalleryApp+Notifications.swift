//
//  ImageGalleryApp+Notifications.swift
//  ImageGallery
//
//  V6.132.1: 抽 extension Notification.Name (12 个 static let, File/View/Edit 菜单 ⌘⇧R ⌘⇧E ⌘M 等) 到独立 file
//    跟 V6.119-131 范式平行 — extension 抽 file 范式 (跟 V6.130.1 同 pattern — 抽段含 ext 起点 + 闭合)
//    0 业务改动, 12 个 notification name 抽走
//
//  关联字段:
//    - ContentView.swift — .onReceive 监听这些 notification
//      .showBatchRenameSheet (P4.2) / .shareRequested (V6.19.0) / .newFolderRequested + .speakRequested (V6.19.5)
//      / .quickLookRequested (V6.74.0) / .navigatePrevRequested / .navigateNextRequested / .markupRequested (V6.94.1)
//      / .selectAllRequested / .deselectAllRequested (V6.95.50) / .sortToggleRequested (V6.96.11)
//    - File/View/Edit 菜单 button 发通知, ContentView 收 (V4.84.0+ V5.59-3 menu 范式)
//

import Foundation

// MARK: - P4.2: 通知名 (File 菜单 ⌘⇧R → ContentView batchRenameSheet 监听)
// V6.19.0 (P0 #1): 加 .shareRequested 通知 (File 菜单 ⌘⇧E → ContentView 弹 NSSharingServicePicker)
// V6.19.5 (P0 #16): 加 .newFolderRequested + .speakRequested (新文件夹菜单 + Speech 朗读)
extension Notification.Name {
    static let showBatchRenameSheet = Notification.Name("com.iridescent.ImageGallery.showBatchRenameSheet")
    static let shareRequested = Notification.Name("com.iridescent.ImageGallery.shareRequested")
    static let newFolderRequested = Notification.Name("com.iridescent.ImageGallery.newFolderRequested")
    static let speakRequested = Notification.Name("com.iridescent.ImageGallery.speakRequested")
    // V6.74.0: View 菜单 ⌘Y / ⌘[ / ⌘] 走 NotificationCenter (跟 .newFolderRequested 同 pattern)
    //   原 ToolbarController.shared.onQuickLook?() 等 closure 永远 nil (configureToolbar 早返没赋值)
    //   menu button 发通知, ContentView .onReceive 转给 model.grid.showQuickLook() / goPrev() / goNext()
    static let quickLookRequested = Notification.Name("com.iridescent.ImageGallery.quickLookRequested")
    static let navigatePrevRequested = Notification.Name("com.iridescent.ImageGallery.navigatePrevRequested")
    static let navigateNextRequested = Notification.Name("com.iridescent.ImageGallery.navigateNextRequested")
    // V6.94.1: Markup (PencilKit 标注) P0 #3 — Edit menu ⌘M 触发
    //   ContentView .onReceive 监听 → showingMarkup = true → 弹 MarkupSheet
    static let markupRequested = Notification.Name("com.iridescent.ImageGallery.markupRequested")
    // V6.95.50: box select 快捷键 (Edit menu ⌘A / ⌘D)
    //   ContentView .onReceive 监听 → 全选 / 取消全选
    static let selectAllRequested = Notification.Name("com.iridescent.ImageGallery.selectAllRequested")
    static let deselectAllRequested = Notification.Name("com.iridescent.ImageGallery.deselectAllRequested")
    // V6.96.11: sort direction toggle 快捷键 (View menu ⇧⌘S)
    //   ContentView .onReceive 监听 → model.toggleSortDirection() (asc ↔ desc)
    //   跟 .shareRequested / .markupRequested 同 pattern (menu button → notification → ContentView)
    static let sortToggleRequested = Notification.Name("com.iridescent.ImageGallery.sortToggleRequested")
    // V6.376 (P2 #2 修真根因 #7): per-photo rating + tag save 失败信号
    //   CellContextMenuModifier 修真根因了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoMetadataUpdateFailed
    //   ContentView .onReceive 监听 → present(GalleryError.photoMetadataUpdateFailed(operation:underlying:))
    //   object: PhotoMetadataUpdateError (operation + underlying SwiftData error)
    //   范式: 跟 .markupRequested 同源 (cell/menu button → notification → ContentView)
    static let photoMetadataUpdateFailed = Notification.Name("com.iridescent.ImageGallery.photoMetadataUpdateFailed")
    // V6.378 (P2 #2 修真根因 #7 follow-up): per-photo folder move save 失败信号
    //   CellContextMenuModifier L135/L145 修真根因了 inline saveWithLog 静默, 改 saveWithLog(onError:) 发 .photoFolderMoveFailed
    //   ContentView .onReceive 监听 → present(GalleryError.photoFolderMoveFailed(operation:folderName:underlying:))
    //   object: PhotoFolderMoveError (operation + folderName + underlying SwiftData error)
    //   修真根因 0 业务变化: folder move 业务 0 变化, 修真根因了 save 失败 toast
    //   跟 .photoMetadataUpdateFailed 同源 (V6.376 rating + tag 修真根因范式)
    //   修真根因 #7 决策点 5 site 修真根因候选 (rating ×3 + tag ×1 + folder ×2) 修真根因, V6.376 + V6.378 = 修真根因 修真根因
    static let photoFolderMoveFailed = Notification.Name("com.iridescent.ImageGallery.photoFolderMoveFailed")
}
