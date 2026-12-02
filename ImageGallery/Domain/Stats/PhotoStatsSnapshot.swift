//
//  PhotoStatsSnapshot.swift
//  ImageGallery
//
//  One-pass sidebar statistics snapshot.
//  A single value feeds sidebar, status bar, and detail pane counts without
//  repeatedly traversing the same photo collection.
//

import Foundation

/// Sidebar count snapshot.
nonisolated struct PhotoStatsSnapshot: Equatable, Sendable {
    /// 图库中照片数（排除 trash）
    var inLibraryCount: Int = 0
    /// 回收站中照片数
    var trashedCount: Int = 0
    /// 待整理：图库中 + folder == nil
    var unfiledCount: Int = 0
    /// 最近 7 天：图库中 + 有效拍摄时间 > cutoff
    var recent7DaysCount: Int = 0
    /// 大图：图库中 + fileSize > 5MB
    var largeFilesCount: Int = 0
    /// 重复图照片数：图库中 + 在某 fileHash 重复组（≥2 张）里
    var duplicatePhotoCount: Int = 0

    var imageCount: Int = 0
    var videoCount: Int = 0
    var audioCount: Int = 0
    var documentCount: Int = 0
    var webLinkCount: Int = 0

    static let zero = PhotoStatsSnapshot()

    /// Computes all sidebar counts in two passes: one for counts/hash groups,
    /// then one for duplicate photo membership.
    /// - 复杂度: 2 遍 O(n)（第 1 遍算 hash group, 第 2 遍算 duplicate count）
    /// - Parameters:
    ///   - photos: 输入 photos 数组
    ///   - largeFileThreshold: 大图阈值（默认 5 MB）
    ///   - now: 当前时间（默认 Date()，测试可注入）
    ///   - calendar: 日历（默认 .current，测试可注入）
    static func compute(
        _ photos: [Photo],
        largeFileThreshold: Int64 = 5_000_000,
        now: Date = Date(),
        calendar: Calendar = .current,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        albumIDsByPhotoID: [UUID: Set<UUID>] = [:]
    ) -> PhotoStatsSnapshot {
        var snapshot = PhotoStatsSnapshot()
        // 7 天 cutoff, using Calendar so tests can inject deterministic time.
        let cutoff = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        // hash group 计数（仅非 trash）— 第 1 遍累加, 第 2 遍算 duplicate photo count
        var hashCounts: [String: Int] = [:]

        // 第 1 遍: 累加非重复计数 + hash counts.
        for photo in photos {
            if photo.isInTrash {
                snapshot.trashedCount += 1
            } else {
                snapshot.inLibraryCount += 1
                switch LibraryMediaKind.candidate(for: photo.fileURL) {
                case .image: snapshot.imageCount += 1
                case .video: snapshot.videoCount += 1
                case .audio: snapshot.audioCount += 1
                case .document: snapshot.documentCount += 1
                case .webLink: snapshot.webLinkCount += 1
                default: break
                }
                if albumIDsByPhotoID[photo.id]?.isEmpty ?? (photo.folder == nil) {
                    snapshot.unfiledCount += 1
                }
                if (metadataByPhotoID[photo.id]?.capturedAt ?? photo.importedAt) > cutoff {
                    snapshot.recent7DaysCount += 1
                }
                if photo.fileSize > largeFileThreshold {
                    snapshot.largeFilesCount += 1
                }
                if let hash = photo.fileHash {
                    hashCounts[hash, default: 0] += 1
                }
            }
        }

        // 第 2 遍: 算 duplicate photo count（hash 出现 ≥ 2 次且非 trash）。
        for photo in photos where !photo.isInTrash {
            if let hash = photo.fileHash, (hashCounts[hash] ?? 0) > 1 {
                snapshot.duplicatePhotoCount += 1
            }
        }

        return snapshot
    }
}
