//
//  Photo.swift
//  ImageGallery
//
//  图片数据模型。用 SwiftData 持久化。
//
//  Rating is a 0–5 metadata value.
//

import Foundation
import SwiftData

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor
final class Photo {
    // ─── 查询索引 ───
    // Filename search and import-date sorting keep real SQLite indexes.
    // Do not switch these to SwiftData's Spotlight indexing attribute:
    // import tracking runs asynchronously against store lifecycle and crashed
    // the unit-test host when temporary ModelContainers were released
    // (2026-12-01 CI: EXC_BAD_ACCESS in NSCoreDataCoreSpotlightDelegate).
    // Index metadata is not part of the entity checksum, so V8 stores still open.
    #Index<Photo>([\.filename], [\.importedAt])

    // ─── 唯一标识 ───
    @Attribute(.unique) var id: UUID

    // ─── 文件信息 ───
    var filename: String
    var fileURL: URL
    var importedAt: Date

    // ─── 图片属性 ───
    var fileSize: Int64
    var width: Int
    var height: Int

    // ─── 用户标记 ───
    var note: String

    // ─── 所属文件夹（nil = 未整理） ───
    var folder: Folder?

    // ─── 标签（多对多关系） ───
    @Relationship(deleteRule: .nullify)
    var tags: [Tag] = []

    // ─── 文件哈希（SHA256 hex），用于识别重复图 ───
    var fileHash: String?

    // ─── 自定义排序顺序（拖拽重排）───
    /// 用 Int 时间戳作为初值(新照片 = 当前时间),保证新建照片的 sortOrder 唯一
    /// 老照片迁移时由网格数据同步流程一次性补值
    var sortOrder: Int = 0

    // ─── 用户评分（工具栏筛选按钮的「评分」维度）───
    /// 0 = 未评分；1-5 = 1-5 星
    /// SwiftData 轻量级自动迁移：新增带默认值的 Int 字段，迁移现有行填 0
    /// 不影响 V1 schema（3 个 @Model 类数量不变；现有 v1ModelsCountIsThree 测试继续通过）
    var rating: Int = 0

    // ─── 回收站时间戳 ───
    /// nil = 在图库中；非 nil = 在回收站中（等待恢复或被永久删除）
    /// 回收站视图通过 `trashedAt != nil` 过滤
    /// 自动清理：trashedAt < now - retentionDays 的项会被永久删除
    /// SwiftData 轻量级自动迁移（新增 Optional 属性）
    var trashedAt: Date?

    // ─── PencilKit Markup 标注数据 ───
    /// nil = 无标注；非 nil = 序列化 plist (NSBezierPath 数组)
    /// Optional field for lightweight migration. Kept inline because markup
    /// plists are usually only a few KB.
    /// 显示时跟原图合成: MarkupService.compose(image:with:)
    var markupData: Data?

    // ─── RAW+JPEG 配对 ───
    /// 配对 RAW 原件路径（JPEG 为主时）。nil = 无配对 RAW。
    /// RAW 作为存档保留在 Photos/，随主文件一起软删除/永久删除/备份。
    ///
    /// 加入于 V5（新增可空列，V4 → V5 轻量迁移）。这个类现在是 V7 的实时模型，
    /// 任何新增持久化字段都必须先冻结 V7 快照并开 V8，否则会重演 2026-11-18 的
    /// `unknownDataStoreSchema` 事故。
    var rawFileURL: URL?

    /// 用户选择的色标；nil 表示无色标。
    var colorLabel: String?

    /// Original public webpage and image URL for browser imports.
    var sourcePageURL: URL?
    var sourceImageURL: URL?

    /// 是否在回收站（等价于 `trashedAt != nil`）
    /// 唯一真相源仍是 `trashedAt`；这是只读 computed property，不引入存储冗余
    var isInTrash: Bool { trashedAt != nil }

    init(filename: String, fileURL: URL, fileSize: Int64, width: Int, height: Int) {
        self.id = UUID()
        self.filename = filename
        self.fileURL = fileURL
        self.importedAt = Date()
        self.fileSize = fileSize
        self.width = width
        self.height = height
        self.note = ""
        self.folder = nil
        self.fileHash = nil
        // 新照片用当前时间戳作为 sortOrder，避免和老照片的 0 冲突。
        self.sortOrder = Int(Date().timeIntervalSince1970)
        // 评分默认未评分（0）；与字段默认值一致，显式赋值更清晰。
        self.rating = 0
    }

    // MARK: - 格式检测
    /// 不支持的格式检测。Computed property 不存 DB, 永远从 fileURL 实时推断。
    var isUnsupportedFormat: Bool {
        !ImportViewModel.supportedImageExtensions.contains(fileURL.pathExtension.lowercased())
    }

    // MARK: - Schema compatibility
}

extension Photo {
    /// 清本 photo 的所有 thumbnail 缓存 — 旋转/编辑/替换 url 时调用
    func invalidateThumbnailCache() {
        ThumbnailCache.shared.invalidate(url: fileURL)
    }
}
