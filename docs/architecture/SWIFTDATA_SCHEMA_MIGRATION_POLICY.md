# SwiftData Schema 与迁移策略

## 当前基线（2026-11-30）

项目处于开发阶段，当前只发布一个 schema 版本：`ImageGallerySchemaV8`（`ImageGalleryCurrentSchema`），直接绑定实时顶层模型 `Photo` / `Folder` / `Tag` / `SmartFolder` / `PhotoMetadata` / `PhotoAlbumMembership`。

- 持久化字段的审核清单是 `ImageGallerySchemaContract.currentEntities`，与 `ImageGallerySchemaTests` 一起构成改动闸门。任何新增、删除、重命名、改类型、改唯一性/索引、改关系或改 delete rule 都是 schema 变更，不是普通模型重构。
- `ImageGalleryMigrationPlan` 只包含 V8、没有任何 stage。
- 历史 V1–V7 及其快照文件已于 2026-11-30 删除，不再保留不可达版本。原因见 `docs/design/SCHEMA-COMPATIBILITY-DECISION-2026-11-30.md`：旧 store 本就不再支持，保留死版本只会让每次模型改动多一份需要维护的假历史。

## 旧库兼容性：明确不支持

开发期早期构建写出的 store 不保证能被当前版本打开。打开失败时：

- `PersistentStoreBootstrap.openCurrentStore` 绝不删除、移动、重置或覆盖 store；
- 显示包含数据库路径的 critical alert，提供 Reveal / Retry / Quit；
- 用户需要自行备份旧库或换用匹配版本，应用不提供自动清空入口。

这是有意的 loud failure，不是遗漏。若未来要恢复兼容，必须按下面的“下一条版本”流程重建快照与 stage，不能在实时类上打补丁。

## 下一次持久化模型变更（V8 → V9）

1. 在任何 V9 模型修改前，先把 V8 冻结成独立嵌套快照（`ImageGallerySchemaV8` 内嵌同名类），并确认当前 store 可打开。
2. 新增独立 `ImageGallerySchemaV9: VersionedSchema`，指向冻结的 V8 快照加一个 stage，不得改写 V8 的 checksum。
3. 只在 V9 中加入目标字段或关系；新增非 optional 字段必须提供可迁移默认值或迁移转换。
4. 在 `ImageGalleryMigrationPlan` 追加且只追加一个 V8 → V9 stage，并更新 `schemas` 列表。
5. 用当前基线生成持久化 fixture，验证升级、关系完整性与失败恢复。
6. 同步更新 `ImageGallerySchemaContract`、`ImageGallerySchemaTests`、`ImageGalleryLibraryFormat` 与本文件。
7. 在与发布版本一致的 macOS/Xcode 组合上运行测试，通过后才切换 `ImageGalleryCurrentSchema`。

## 禁止操作

- 不直接修改已发布版本的 `versionIdentifier` 或 `models` 列表。
- 不把冻结快照改回实时顶层类。
- 不依赖“SwiftData 应该会容忍多几个字段”的隐式迁移。
- 不在 production store 上首次验证 custom migration。
- 不为了“补齐历史”重新引入 V1–V7 快照；需要历史请查 git 历史或归档文档。

## 发布核对

- [ ] `ImageGallerySchemaV8` 的 checksum 未被静默改写（`ImageGallerySchemaTests` 通过）。
- [ ] `ImageGalleryMigrationPlan` 只有 V8、无 stage；引入新版本时只有一个相邻 stage。
- [ ] `ImageGalleryLibraryFormat.currentSchemaVersion` 与 `readableBackupSchemaVersions` 只含当前基线。
- [ ] 打开旧 store 失败走 loud failure，且没有删除/移动/重置行为。
- [ ] 新版本有独立快照、磁盘 fixture 升级测试和失败恢复测试。
- [ ] 已保留升级前 store 备份，并记录 Xcode/macOS 验证版本。
