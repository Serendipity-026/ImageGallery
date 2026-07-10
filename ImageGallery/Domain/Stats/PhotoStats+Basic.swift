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

    /// 回收站照片 fileSize 之和 (sum of trashed photos fileSize).
    static func trashedSize(_ photos: [Photo]) -> Int64 {
        photos.filter(\.isInTrash).reduce(0) { $0 + $1.fileSize }
    }

    // MARK: - 聚合

    /// 所有照片总占用字节数
    static func totalSize(_ photos: [Photo]) -> Int64 {
        photos.reduce(0) { $0 + $1.fileSize }
    }
}
