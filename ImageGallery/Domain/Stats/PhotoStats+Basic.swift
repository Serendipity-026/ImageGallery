//
//  PhotoStats+Basic.swift
//  ImageGallery
//
//  V6.156.1: 抽 过滤 + 聚合 段 → 独立 file
//    - 段 1 (过滤): trashed (active, 回收站过滤) + 4 个 0 production reader 死代码 (P3-8 删)
//    - 段 2 (聚合): totalSize (active, 所有照片总字节数)
//    - 跟 V6.144 / V6.154 / V6.155 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 324 → 301 (-23 行, -7%)
//    - 业务 0 改动, 引用方 PhotoStats.trashed / PhotoStats.totalSize 不变
//

import Foundation

extension PhotoStats {
    // MARK: - 过滤

    /// 回收站中的照片（trashedAt != nil）
    static func trashed(_ photos: [Photo]) -> [Photo] {
        photos.filter(\.isInTrash)
    }

    /// V6.166.9: 复活 trashedSize — P3-19 误删, 测试 PhotoStatsTests 仍用
    ///   行为: sum of trashed photos fileSize
    static func trashedSize(_ photos: [Photo]) -> Int64 {
        photos.filter(\.isInTrash).reduce(0) { $0 + $1.fileSize }
    }

    // P3-8 (dead code cleanup): 删 4 个 0 production reader 公开 API
    //   - inLibrary (V3.6.1) — V6.95.50 PhotoStatsSnapshot 取代, SidebarView 走 snapshot
    //   - unfiled (V3.6.1) — 同上, sidebar unfiled row 走 snapshot.unfiledCount
    //   - recent7DaysCount (V6.13.4) — V6.95.50 SidebarView 走 snapshot, 0 caller
    //   - largeFilesCount (V6.13.4) — 同上, 0 caller
    //   V5.8 favorites() 删除同款模式 (V5.7 砍 .favorites 侧边栏后无 caller)
    //   P3-19 删 trashedSize / duplicatesToPurge (P3-19.1 删 GridViewModel 唯一 caller 后 0 reader)
    //   保留: trashed (active) + inLibraryCount(folder/tag) (active) + totalSize/duplicateGroups/daysUntilPurge/filtered/smartFolderCount/folderFilter/tagFilter/shapeFilter/ratingFilter/groupByDate (全部 active)

    // MARK: - 聚合

    /// 所有照片总占用字节数
    static func totalSize(_ photos: [Photo]) -> Int64 {
        photos.reduce(0) { $0 + $1.fileSize }
    }
}
