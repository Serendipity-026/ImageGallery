//
//  PhotoStats+Basic.swift
//  ImageGallery
//
//  Basic PhotoStats filters and aggregate counts.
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
