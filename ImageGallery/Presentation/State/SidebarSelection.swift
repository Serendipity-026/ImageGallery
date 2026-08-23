//
//  SidebarSelection.swift
//  ImageGallery
//
//  Sidebar selection state.
//  Folder, tag, and smart-folder selections store UUIDs instead of SwiftData
//  model references so deleted objects resolve cleanly on the next fetch.
//

import Foundation

/// 侧边栏选中项类型
enum SidebarSelection: Hashable {
    case all
    case favorites
    case unfiled
    case duplicates

    // 内置智能文件夹。
    case recent7Days       // 最近 7 天导入
    case largeFiles        // 大图 > 5MB

    case folder(UUID)
    case tag(UUID)
    case albums
    case tags

    case recentlyDeleted

    // 用户自定义智能文件夹。
    case smartFolder(UUID)
}
