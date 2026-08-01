# SwiftData Schema 与迁移策略

## 当前发布基线

`ImageGallerySchemaV1` 至 `ImageGallerySchemaV4` 是已经形成的 schema 历史，必须视为不可变。当前应用以 V4 打开数据库，迁移链为 V1 → V2 → V3 → V4：

- V2 新增 `SmartFolder`。
- V3 新增独立的 `PhotoMetadata` 真相源。
- V4 新增 `PhotoAlbumMembership` 多相簿连接实体。

现有模型中，持久化字段的审核清单位于 `ImageGallerySchemaContract.v4Entities`。它与 `ImageGallerySchemaTests` 一起作为改动闸门：任何新增、删除、重命名、改类型、改唯一性/索引、改关系或改 delete rule 的操作，都是 schema 变更，而不是普通模型重构。

## 禁止操作

- 不修改 V1–V4 的 `models` 列表、版本号或迁移顺序。
- 不为了“补齐历史”修改旧 schema 的模型定义。已发布 store 的 checksum 和实体映射必须保持稳定。
- 不依赖“当前 `@Model` 多几个字段，SwiftData 应该会容忍”的隐式迁移行为。
- 不在 production store 上首次验证 custom migration。

## 下一次持久化模型变更（V5）

1. 在任何 V5 模型修改发生前，先使用当前 V4 代码生成并保存磁盘型 fixture。
2. 新增独立的 V5 `VersionedSchema`，不得回改 V1–V4 的版本号、模型清单或迁移阶段。
3. 只在 V5 模型中加入目标字段或关系，并为新增非 optional 字段提供可迁移的默认值或迁移转换。
4. 在 `ImageGalleryMigrationPlan` 追加一个 V4 → V5 stage；每个 stage 只迁移相邻版本。
5. fixture 至少覆盖照片、文件夹、标签、回收站、智能文件夹、元数据与多相簿关系。
6. 在与发布版本一致的 macOS/Xcode 组合上运行升级测试；测试成功后才将 App 默认 schema 切到 V5。

## 失败策略

`ImageGalleryApp.openPersistentContainer` 不会删除、移动或重置 store。迁移无法打开时，应向用户显示数据库路径并允许重试或退出；恢复工具必须是单独、显式且可备份的操作。

## 发布核对

- [ ] V1–V4 schema 未变。
- [ ] 新 schema 有独立模型快照和新版本号。
- [ ] migration plan 仅新增相邻阶段。
- [ ] 磁盘 fixture 升级、关系完整性和失败恢复测试通过。
- [ ] 已保留升级前 store 备份，并记录 Xcode/macOS 验证版本。
