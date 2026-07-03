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
    // V6.176.1 (P1 polish): 简化检测逻辑 — 之前 `foldersNeedBackfill = (有 0) AND (有非 0)` 跳过重排
    //   问题: 旧库全 0 (没回填过) → 走回填 → 5 folder 赋 0,1,2,3,4 OK
    //         已回填过 0,1,2,3,4 后用户加新 folder → 新 folder order=0 → 跟老 folder[0] 撞 (sidebar 重排)
    //   修法: 检测改为"全 0 才回填" (跟原"全 0 或全非 0" 行为一致, 简化逻辑)
    //   真正的根因修在 V6.176.3: createFolder 算 nextOrder, 新 folder 不会撞 0
    //   0 行为改: 全 0 → 走回填; 全非 0 → 跳过; 混合 → 跳过 (跟原一致, 简化表达)
    func backfillSortOrderIfNeeded() {
        guard !didBackfillSortOrder else { return }
        didBackfillSortOrder = true
        // V6.176.1: 检测改为"全 0 才回填" — 简化 (原 (有 0) AND (有非 0) 表达冗余)
        if folders.allSatisfy({ $0.order == 0 }) {
            let sortedFolders = folders.sorted { $0.createdAt < $1.createdAt }
            for (index, folder) in sortedFolders.enumerated() {
                folder.order = index
            }
        }
        // Tag: 同模式
        if tags.allSatisfy({ $0.order == 0 }) {
            let sortedTags = tags.sorted { $0.createdAt < $1.createdAt }
            for (index, tag) in sortedTags.enumerated() {
                tag.order = index
            }
        }
        modelContext.saveWithLog()
    }
}
