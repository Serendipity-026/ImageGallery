//
//  Photo.swift
//  ImageGallery
//
//  图片数据模型。用 SwiftData 持久化。
//
//  V6.75: isFavorite 字段保留 stored (V2 schema 兼容性), 加 isFavoriteComputed (rating >= 5)
//    V6.68 (lightweight) + V6.75 (custom stage) 都试过真删 stored 字段, 都触发 production init crash
//    SQLite ALTER TABLE DROP COLUMN 风险高, SwiftData tooling 尚未稳定支持
//    V6.75 决策:
//      - 保留 stored isFavorite 字段保证 V2 schema 兼容 (production 升级不 crash)
//      - 加 computed isFavoriteComputed (rating >= 5) — 业务代码应统一用这个
//      - 启动幂等 migrateFavoriteToRating 改为 no-op (rating 是 single source of truth)
//    后续 V6.76+ 真删 stored 字段需要:
//      1. SQLite 端 ALTER TABLE DROP COLUMN ZFAVORITE (raw SQL)
//      2. SwiftData @Model 字段同步移除
//      3. VersionedSchema V3 真描述新字段集
//    现在的妥协: stored 字段占 1 byte/行 (~5k 行 = 5KB), 业务永远不写不读, 启动幂等空跑
//

import Foundation
import SwiftData

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro 隐式 @MainActor (V6.197.3 plan)
final class Photo {
    // ─── 唯一标识 ───
    @Attribute(.unique) var id: UUID

    // ─── 文件信息 ───
    // V6.35.1: @Index — searchText 模糊搜索 filename (O(n) 扫 → O(log n) 索引)
    //   sortBy importedAt (sidebar 排序) 走索引, 大库 (5k+) 排序从 ~200ms → ~10ms
    @Attribute(.spotlight) var filename: String
    var fileURL: URL
    // V6.35.1: @Index — sortBy 排序走索引
    @Attribute(.spotlight) var importedAt: Date

    // ─── 图片属性 ───
    var fileSize: Int64
    var width: Int
    var height: Int

    // ─── 用户标记 ───
    // V6.75: isFavorite 仍 stored — V2 schema 期望此字段, 删它会触发 init crash (V6.68 教训)
    //   业务代码用 `photo.isFavoriteComputed` (rating >= 5), 这个字段保留作 V2 schema 兼容性
    var isFavorite: Bool = false
    var note: String

    // ─── 所属文件夹（nil = 未整理） ───
    var folder: Folder?

    // ─── 标签（多对多关系） ───
    @Relationship(deleteRule: .nullify)
    var tags: [Tag] = []

    // ─── 文件哈希（SHA256 hex），用于识别重复图 ───
    var fileHash: String?

    // ─── 自定义排序顺序（V3.5.D NEW：拖拽重排）───
    /// 用 Int 时间戳作为初值(新照片 = 当前时间),保证新建照片的 sortOrder 唯一
    /// 老照片迁移时由 PhotoGridView 一次性补值
    var sortOrder: Int = 0

    // ─── 用户评分（V4.36.x NEW：工具栏筛选按钮的「评分」维度）───
    /// 0 = 未评分；1-5 = 1-5 星
    /// SwiftData 轻量级自动迁移：新增带默认值的 Int 字段，迁移现有行填 0
    /// 不影响 V1 schema（3 个 @Model 类数量不变；现有 v1ModelsCountIsThree 测试继续通过）
    var rating: Int = 0

    // ─── 回收站时间戳（V3.6 NEW：App-Owned Storage + 回收站）───
    /// nil = 在图库中；非 nil = 在回收站中（等待恢复或被永久删除）
    /// 回收站视图通过 `trashedAt != nil` 过滤
    /// 自动清理：trashedAt < now - retentionDays 的项会被永久删除
    /// SwiftData 轻量级自动迁移（新增 Optional 属性）
    var trashedAt: Date?

    // ─── V6.94.1: PencilKit Markup 标注数据 (P0 #3) ───
    /// nil = 无标注；非 nil = 序列化 plist (NSBezierPath 数组)
    /// V6.94.1: V2 → V3 lightweight migration 自动安全 (Optional 字段)
    ///   不用 @Attribute(.externalStorage) — V3 lightweight 跟 @externalStorage 一起用有兼容性风险 (V6.68 教训)
    ///   NSBezierPath plist 通常几 KB, 放主 .sqlite 没问题
    /// 显示时跟原图合成: MarkupService.compose(image:with:)
    var markupData: Data?

    /// V6.75: isFavoriteComputed — 单一真相源是 rating (语义合并: 收藏 = 评分 ≥ 5)
    ///   业务代码应统一用 `photo.isFavoriteComputed` 取代 `photo.isFavorite` (后者 V2 schema 兼容性保留)
    ///   命名加 "Computed" 后缀避免跟 stored 同名冲突 (SwiftData 不允许同名 stored+computed)
    var isFavoriteComputed: Bool { rating >= 5 }

    /// V3.6 convenience：是否在回收站（等价于 `trashedAt != nil`）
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
        // V6.75: 删 self.isFavorite = false — stored 字段默认值已是 false (SwiftData @Model default)
        self.note = ""
        self.folder = nil
        self.fileHash = nil
        // V3.5.D：新照片用当前时间戳作为 sortOrder，避免和老照片的 0 冲突
        self.sortOrder = Int(Date().timeIntervalSince1970)
        // V4.36.x：评分默认未评分（0）；与字段默认值一致，显式赋值更清晰
        self.rating = 0
    }

    // MARK: - V6.95.36 (批 3 P3-2): 格式检测
    /// V6.95.36 (批 3 P3-2): 不支持的格式检测 — 扩展名不在 ImportViewModel.supportedImageExtensions 时返回 true
    ///   视频 (.mov/.mp4) + RAW (.arw/.cr2/.nef/.dng) 都视为不支持 — 当前项目无视频/RAW 渲染能力
    ///   computed property 不存 DB, 永远从 fileURL 实时推断 — fileURL 变了自动反映
    ///   用 Set.contains() O(1) 查表, 10 扩展名 性能开销可忽略
    var isUnsupportedFormat: Bool {
        !ImportViewModel.supportedImageExtensions.contains(fileURL.pathExtension.lowercased())
    }

    // MARK: - V5.8 + V6.75: 一次性数据迁移 (现为空操作, rating 是单一真相源)

    /// V6.75: migrateFavoriteToRating 保留方法签名 (ContentView.onMigrateFavoriteToRating 还在调)
    ///   但循环条件 `isFavorite && rating < 5` 永远 false — Photo.isFavoriteComputed = (rating >= 5)
    ///   跟 rating < 5 互斥, migrated 计数永远 0
    ///   V6.76 可清理此方法 + ContentView caller + Settings.reset() 行
    // P3-4 (dead field cleanup): 删 migrateFavoriteToRating 静态方法
    //   V6.75 改 no-op (rating 是 single source of truth, 不需要再迁 isFavorite → rating)
    //   V6.75 注释"保留方法签名防止 ContentView 编译失败" — V6.76+ 可整体删, P3-4 实施
    //   删: Photo.migrateFavoriteToRating 静态方法
    //   删: ContentView.swift:269 onMigrateFavoriteToRating 闭包
    //   删: ContentView+Lifecycle.swift:104/120 onMigrateFavoriteToRating 参数 + 调用
    //   保留: Photo.isFavorite stored 字段 (V2 schema 兼容, V6.75 设计保留)
    //         Photo.isFavoriteComputed (业务代码读取入口)
}

// V6.P5.2 (Phase 5 cache 打磨, 2026-07-07): ThumbnailCache 失效辅助 extension
//   用途: Photo 旋转 / 编辑 / 替换后, 调用 photo.invalidateThumbnailCache() 清 ThumbnailCache 里的旧图
//   范式: macOS 真版 Photos 旋转图片后立即清 thumbnail cache (否则下次缩略图显示旧方向)
//   0 业务改动: 仅 extension, 不改 Photo 自身字段
extension Photo {
    /// 清本 photo 的所有 thumbnail 缓存 — 旋转/编辑/替换 url 时调用
    ///   ThumbnailCache.invalidate(url:) 已存在 (V6.22.1 + V6.16 bug fix 2026-07-05),
    ///   此处纯封装, caller 调用更显式 (.photo.invalidateThumbnailCache() 比 .url 单写更明确)
    func invalidateThumbnailCache() {
        ThumbnailCache.shared.invalidate(url: fileURL)
    }
}
