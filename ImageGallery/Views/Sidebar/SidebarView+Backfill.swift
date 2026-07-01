//
//  SidebarView+Backfill.swift
//  ImageGallery
//
//  Sidebar 一次性 backfill (folder/tag order 字段回填)
//  V6.96.38.3: 从 SidebarView.swift 抽出 — 1 抽 24 行
//    - backfillSortOrderIfNeeded 独立抽出, future 加 SmartFolder order 回填范式一致
//  - @State didBackfillSortOrder 留主 file (property wrapper 不能 extension 内 declare)
//
//  V6.95.10: 旧数据 order 全 0, 按 createdAt 顺序赋 0, 1, 2...
//   guard @State didBackfillSortOrder 避免重复触发
//   SwiftData lightweight migration 加 order: Int = 0 字段, V3 → V4 自动加列 (default 0)
//   但默认 0 会让 list 顺序跟 createdAt 顺序不一致, 需要运行时回填
//  V6.68/V6.75 教训: 不用 custom migration stage (闭包在 SQLite store 跑有 abort 风险)
//   改用 runtime 回填, 一次性, 安全
//

import SwiftUI

extension SidebarView {
    // V6.95.10: 一次性回填 — 旧数据 order 全 0, 按 createdAt 顺序赋 0, 1, 2...
    //   guard @State didBackfillSortOrder 避免重复触发
    //   SwiftData lightweight migration 加 order: Int = 0 字段, V3 → V4 自动加列 (default 0)
    //   但默认 0 会让 list 顺序跟 createdAt 顺序不一致, 需要运行时回填
    //   V6.68/V6.75 教训: 不用 custom migration stage (闭包在 SQLite store 跑有 abort 风险)
    //   改用 runtime 回填, 一次性, 安全
    func backfillSortOrderIfNeeded() {
        guard !didBackfillSortOrder else { return }
        didBackfillSortOrder = true
        // Folder: 检测是否需要回填
        let foldersNeedBackfill = folders.contains(where: { $0.order == 0 })
            && folders.contains(where: { $0.order != 0 })
        if !foldersNeedBackfill {
            // 全 0 或全非 0: 第一次回填 (按 createdAt 顺序赋值)
            let sortedFolders = folders.sorted { $0.createdAt < $1.createdAt }
            for (index, folder) in sortedFolders.enumerated() {
                folder.order = index
            }
        }
        // Tag: 同模式
        let tagsNeedBackfill = tags.contains(where: { $0.order == 0 })
            && tags.contains(where: { $0.order != 0 })
        if !tagsNeedBackfill {
            let sortedTags = tags.sorted { $0.createdAt < $1.createdAt }
            for (index, tag) in sortedTags.enumerated() {
                tag.order = index
            }
        }
        modelContext.saveWithLog()
    }
}
