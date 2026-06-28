# SwiftData V3 Schema 实施计划 (2026-06-29)

> **目的**: 详细规划 V3 schema 实施步骤, 为 B.2 债务 1 提供可执行路径
> **触发**: Comprehensive audit B.2 债务 1 — 当前 V2 schema 与 runtime 字段集漂移, 依赖 SwiftData 隐式容错
> **现状**: V2 schema (V3.6.7 + P4.1 加 SmartFolder) + V6.95.16.10 删 V3 schema (Duplicate version checksums 错误)

## 1. 根因分析 (V6.95.16.10 失败教训)

**为什么 V3 实施会触发 "Duplicate version checksums detected" 错误**：

SwiftData `VersionedSchema` 通过 `versionChecksum` 区分 schema 版本。生成 checksum 的依据是 `static var models: [any PersistentModel.Type]` 数组。

V6.94.1 错误方案：
```swift
enum ImageGallerySchemaV3: VersionedSchema {
    static var models: [any PersistentModel.Type] {
        [Photo.self, Folder.self, ...]  // 顶层 @Model
    }
}
// Photo 是顶层 @Model — SwiftData macro 算 V2 和 V3 的 checksum 时都包含同一个 Photo class
// → 2 个 schema 的 checksum 完全一样 → "Duplicate version checksums detected"
```

**正确方案** — **nested V3 model**（V6.94.1 没这么做）：
```swift
enum ImageGallerySchemaV3: VersionedSchema {
    @Model final class Photo { /* 字段镜像 */ }  // nested!
    @Model final class Folder { /* 字段镜像 */ }
    // ...
    static var models: [any PersistentModel.Type] {
        [Photo.self, Folder.self, ...]  // nested V3.Photo
    }
}
```

`V3.Photo` 是 nested 在 enum 里的 @Model，跟顶层 `Photo` 是不同类 → SwiftData macro 生成不同 checksum。

## 2. 实施步骤 (估算 1.5-2 天)

### 2.1 写 4 个 nested V3 model (1 天)

```swift
enum ImageGallerySchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] {
        [V3Photo.self, V3Folder.self, V3Tag.self, V3SmartFolder.self]
    }
    
    @Model final class V3Photo {
        @Attribute(.unique) var id: UUID
        @Attribute(.spotlight) var filename: String
        @Attribute(.spotlight) var importedAt: Date
        var fileURL: URL
        var fileSize: Int64
        var width: Int
        var height: Int
        var note: String
        // V6.95.16.10: isFavorite 改 computed, 不开 V3 schema — 此处 V3 仍保留 stored 字段防 schema 破坏
        // V6.95.39: 决定 V3Photo isFavorite computed? — 见 §2.3
        var trashedAt: Date?
        var rating: Int
        var folder: V3Folder?
        var fileHash: String?
        var sortOrder: Int
        var markupData: Data?  // V6.94.1 加
    }
    
    @Model final class V3Folder { /* 镜像 */ }
    @Model final class V3Tag { /* 镜像 */ }
    @Model final class V3SmartFolder { /* 镜像 */ }
}
```

### 2.2 加 V2→V3 migration stage (0.5 天)

```swift
// ImageGalleryMigrationPlan.swift
static var stages: [MigrationStage] {
    [
        .lightweight(fromVersion: V1.self, toVersion: V2.self),
        .lightweight(fromVersion: V2.self, toVersion: V3.self)  // 新增
    ]
}
```

`lightweight` 适用场景：V3 schema 字段集 ⊇ V2 schema（V3 多 markupData 字段是新增，其他都跟 V2 一致）。SwiftData 自动检测差异并加列。

### 2.3 Photo.isFavorite V3 处理 (0.5 天决策)

V3Photo 是否保留 stored `isFavorite` 字段？V6.75 决策："保留 stored 防 schema 破坏"。V3 决策：
- **选项 A**: V3Photo 跟顶层 Photo 一致 — 保留 stored, computed 派生 (V6.75 同源)
- **选项 B**: V3Photo 完全删 stored (V6.68 试过, production init crash)
- **选项 C**: V3 不开 isFavorite 字段 (顶层 computed 派生, V3 schema 不描述)

**推荐选项 A** (跟顶层一致, 保持 SwiftData 容忍语义, 0 风险)。

### 2.4 ImageGalleryApp 加载 V3 (0.25 天)

```swift
let schema = Schema(versionedSchema: ImageGallerySchemaV3.self)
let container = try ModelContainer(
    for: schema,
    migrationPlan: ImageGalleryMigrationPlan.self
)
```

## 3. 验证步骤

### 3.1 lightweight 迁移测试 (0.5 天)

1. 准备 V2 store 数据 (含 100 张 photo)
2. 启动 V3 app, 验证自动迁移
3. 验证 Photo 数据完整 (id/filename/importedAt 等)
4. 验证 markupData 字段空 (V2 没有, V3 新增)
5. 验证 isFavorite stored 字段 (V2 已有, V3 保留)

### 3.2 回归测试 (0.5 天)

1. Photo @Query 全部 view (ContentView/PhotoGridView/SidebarView) 拉数据 OK
2. Photo.init 正常 (10 字段全部赋值)
3. Schema 切换无 crash (V1 → V2 → V3)

## 4. 风险评估

| 风险 | 概率 | 影响 | 缓解 |
|---|---|---|---|
| Duplicate version checksums 复发 | 中 | 高 (V2 store 启动崩溃) | 严格用 nested V3 model, 不引用顶层 |
| lightweight 迁移失败 | 低 | 高 (V2 store 数据丢失) | 完整备份 V2 store 测试 + 保留 V2 启动 fallback |
| V3Photo 字段漂移 (跟顶层不一致) | 中 | 中 (数据异常) | 自动化测试: 镜像校验, 顶层字段 + V3Photo 字段必须一致 |
| macro 沙盒 (sandbox 限制 xcodebuild) | 已存在 | 低 | Xcode IDE 内手跑完整 build |

## 5. 推迟决策 (2026-06-29 当前状态)

**当前 V2 schema 已知"runtime 字段集 ≠ schema 字段集"** — SwiftData 隐式容错 (V6.95.16.10 决策):
- 顶层 Photo 字段 (含 V6.94.1 markupData) > V2 schema 描述字段
- SwiftData 容忍多余列 (markupData 存了但 V2 schema 不知道)
- V2 store 老 isFavorite 列 (V6.75 computed 后停用) 永久保留, 0 副作用

**V3 实施成本** 1.5-2 天 + 验证 0.5 天 = **2-2.5 天**。在 V1.0.0 阻塞清单中是 1 天估算, **实际低估**。

**推迟到 V1.1+** 决策 (本轮综合决策):
- V1.0.0 阻塞改为 1.5-2 天 (V3 真实施)
- 当前 V2 + 隐式容错短期 OK (1-2 月)
- V1.1+ 实施 V3 时, 同步在 ImageGallerySchemaTests 加 V3 nested model 镜像校验

**V1.0.0 阻塞清单更新** (B.2 债务 1 1 天 → 1.5-2 天):
- 1.5-2 天实际成本 + 1.5-2 天 V3 实施
- 阻塞发布? **否** — V2 + 隐式容错短期可接受, V1.0.0 可不带 V3 发版 (需在 release notes 标注"已知 V2 schema 漂移, V1.1 修复")

## 6. V1.0.0 决策 (2026-06-29)

**决策**: V3 schema 推到 V1.1+ 实施
- V1.0.0 阻塞清单移除 B.2 债务 1
- V1.0.0 release notes 标注已知 V2 schema 漂移 + V1.1 修复计划
- V1.0.0 阻塞清单从 2.25 天 (5 项) 变 **0.75 天 (3 项)** (V3 推迟 + 验证 1/2 仍保留)
- 风险: V1.0.0 后用户升级 macOS / SwiftData 升级时, V2 schema 隐式容错可能失效 → **V1.1 必须先做 V3**

**实施触发**:
- V1.0.0 release 前最后 1 周再评估 (看是否还有时间)
- V1.0.0 后立即排 V1.1 第一个 sprint

## 7. 相关 commit

- V3.6.7 — V1/V2 schema 引入
- P4.1 — V2 加 SmartFolder
- V6.75 — Photo.isFavorite 改 computed
- V6.95.16.10 — 删 V3 schema (V6.94.1 失败教训)
- V6.95.36 (P3-2) — Photo.isUnsupportedFormat computed (本次审计)
- V6.95.39 (本计划) — V3 推迟到 V1.1+ 决策
