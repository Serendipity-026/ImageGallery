//
//  PhotoStats+Relations.swift
//  ImageGallery
//
//  V6.156.2: 抽 重复图分组 + 关系 count + 剩余天数 段 → 独立 file
//    - 段 3 (重复图): duplicateGroups (active, V3.6.15 清理工具用)
//    - 段 4 (关系): inLibraryCount(folder/tag) (active, sidebar count 用)
//    - 段 5 (剩余天数): daysUntilPurge (active, V3.6.6 Trash UX 增强)
//    - 跟 V6.156.1 范式一致: 纯 enum extension 段抽到独立 file
//    - 主 file 301 → 250 (-51 行, -17%)
//    - 业务 0 改动, 引用方 PhotoStats.duplicateGroups / .inLibraryCount / .daysUntilPurge 不变
//

import Foundation

extension PhotoStats {
    // MARK: - 重复图分组（V3.6.15 清理工具用）

    /// 按 fileHash 分组，每组 ≥ 2 张为重复组
    /// - 返回：[[Photo]]，每组内按 importedAt 降序（最新优先）
    /// - fileHash == nil 的照片跳过（无法判断重复）
    static func duplicateGroups(in photos: [Photo]) -> [[Photo]] {
        let groups = Dictionary(grouping: photos) { $0.fileHash }
        return groups
            .compactMap { (hash, photos) -> [Photo]? in
                guard hash != nil, photos.count >= 2 else { return nil }
                return photos.sorted { $0.importedAt > $1.importedAt }
            }
            .sorted { $0.count > $1.count }  // 重复多的组排前面
    }

    /// V6.166.9: 复活 duplicatesToPurge — P3-19 误删, 测试 PhotoStatsTests 仍用
    ///   行为: 每组按 importedAt 降序, 保留最新 1 张, 其余为可清理列表
    ///   单张 (count<2) / nil fileHash: 跳过
    ///   测试期望 [oldest, newest, orphan] → [oldest] (orphan 不重, newest 保留)
    static func duplicatesToPurge(in photos: [Photo]) -> [Photo] {
        let groups = Dictionary(grouping: photos) { $0.fileHash }
        return groups
            .compactMap { (hash, photos) -> [Photo]? in
                guard hash != nil, photos.count >= 2 else { return nil }
                let sorted = photos.sorted { $0.importedAt > $1.importedAt }
                return Array(sorted.dropFirst())  // 保留最新 1 张, 其余 purge
            }
            .flatMap { $0 }
    }

    // MARK: - 关系对象上的 count

    /// 文件夹下"图库"照片数（排除 trashed 的）
    /// V3.6.4 修复：之前 folder.photos.count 包括 trashed 的，跟 grid 实际显示数不一致
    // access-scan: ignore duplicate_member Swift 合法 func 重载 — 不同 domain 类型 (Folder vs ImageGallery.Tag), 参数类型不同
    static func inLibraryCount(_ folder: Folder) -> Int {
        folder.photos.lazy.filter { !$0.isInTrash }.count
    }

    /// 标签下"图库"照片数（排除 trashed 的）
    /// V3.6.4 修复：同上，tag.photos.count 也包括 trashed 的
    static func inLibraryCount(_ tag: ImageGallery.Tag) -> Int {
        tag.photos.lazy.filter { !$0.isInTrash }.count
    }

    // MARK: - 剩余天数（V3.6.6 Trash UX 增强）

    /// 计算距离永久删除还剩多少天
    /// - Parameters:
    ///   - trashedAt: 进入回收站的时间（nil = 未在回收站）
    ///   - retentionDays: 保留时长（来自 @AppStorage）
    ///   - now: 当前时间（默认 Date()，测试可注入）
    /// - Returns: 剩余天数，nil = 未在回收站
    ///   - 0 = 即将过期（< 1 天）
    ///   - 负数 = 已过期（> retentionDays 天未清理）
    static func daysUntilPurge(
        trashedAt: Date?,
        retentionDays: Int,
        now: Date = Date()
    ) -> Int? {
        guard let trashedAt = trashedAt else { return nil }
        let elapsed = now.timeIntervalSince(trashedAt)
        let total = Double(retentionDays) * TimeConstants.secondsPerDay
        let remaining = total - elapsed
        return Int(remaining / TimeConstants.secondsPerDay)
    }
}
