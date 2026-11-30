# 决定：开发阶段不承诺旧图库兼容

- 状态：已决定（2026-11-30，用户确认）
- 影响范围：SwiftData schema、迁移计划、备份格式版本、发布说明、首启失败处理
- 决策人：项目负责人
- 关联：`docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md`、`ImageGallery/Data/Persistence/ImageGalleryMigrationPlan.swift`、`ImageGallery/Core/Constants/ImageGalleryLibraryFormat.swift`

## 决定

本项目仍在开发阶段，**不承诺兼容历史图库**。任何一个开发期 schema 版本都可以成为"当前唯一受支持格式"，旧版本 store 打不开时属于预期行为，不视为缺陷。

## 因此成立的事

1. 不需要为 V1–V7 维护"旧库可打开"的兼容承诺；已发布形状（含 `isFavorite` 列）可以被移除并改变 checksum。
2. 迁移链只需保证**当前基线内部自洽**：当前 schema 能创建库、重开库、备份/恢复；不再需要"从任意历史版本迁移上来"的可达性保证。
3. 发布说明可以明示"本版本不兼容旧图库"，无需提供自动升级路径。

## 仍然必须遵守的边界

1. **禁止自动清空、覆盖、移动或重建用户图库**（沿用既有硬约束）。schema 不匹配时依旧 loud fail：弹出说明并退出，保留 Reveal 入口。
2. 失败必须可诊断：日志写明期望/实际版本，不吞错（在途改造已按此实现 `PersistentStoreBootstrap`）。
3. 开发期若提供"重置图库"便利入口，必须由用户显式确认，且默认只在 DEBUG 构建中出现；Release 构建不提供自动重置。
4. 删列/改 checksum 之后，旧库处理方式要在代码注释里**一句话说清**，不允许同时存在"intentionally breaks compatibility"与"preserve released checksums"这类互相矛盾的注释。

## 待执行清单（2026-11-30 已全部完成）

- [x] `ImageGalleryMigrationPlan.swift`：只保留 `[ImageGallerySchemaV8.self]`，`stages` 为空；注释改为单一基线 + loud fail 说明。
- [x] 历史快照文件 V4/V5/V6/V7 与 `ImageGallerySchema.swift` 中的 V1–V3 定义全部删除；`ImageGallerySchemaContract` 收敛为 `currentEntities`。
- [x] `ImageGalleryLibraryFormat.swift`：`currentSchemaVersion = "8.0.0"`，`readableBackupSchemaVersions` 只含当前基线；`ImageGallerySchemaTests` 断言同步。
- [x] 迁移测试改造：`PhotoMetadataBackfillTests`、`PhotoColorLabelPersistenceTests`、`ProjectHierarchyPersistenceTests` 与 `PhotoAlbumMembershipTests` 改为"当前 schema 建库 → 关闭 → 重开 → 字段/关系保留"。
- [x] `docs/architecture/SWIFTDATA_SCHEMA_MIGRATION_POLICY.md` 按本决定重写。
- [x] `ARCHITECTURE.md` 第 6.1 节、`CONTRIBUTING.md` SwiftData 一节、`docs/ROADMAP.md` 阶段描述一并校正；`scripts/tests/test_static_scan_contracts.py` 的 SchemaSnapshotContractTests 改为"只允许 V8、快照不得回归"。

## 理由

开发阶段维护 8 段 lightweight 迁移与 7 个冻结快照，成本集中在错误的地方：每次改实体都要担心历史 checksum、迁移测试因为引用"被改过的旧快照"而永远自洽（拦不住真实漂移），且从未有真实用户依赖这些版本。明确放弃兼容后，schema 只需一个当前基线 + 一个版本化节奏，迁移责任从"考古"变成"向前"。
