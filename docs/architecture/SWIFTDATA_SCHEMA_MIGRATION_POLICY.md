# SwiftData Schema 与迁移策略

## 当前发布基线

`ImageGallerySchemaV1` 至 `ImageGallerySchemaV5` 是已经形成的 schema 历史，必须视为不可变。当前应用以 V5 打开数据库，迁移链为 V1 → V2 → V3 → V4 → V5：

- V2 新增 `SmartFolder`。
- V3 新增独立的 `PhotoMetadata` 真相源。
- V4 新增 `PhotoAlbumMembership` 多相簿连接实体。
- V5 新增可空列 `Photo.rawFileURL`（RAW+JPEG 配对）。

现有模型中，持久化字段的审核清单位于 `ImageGallerySchemaContract.v5Entities`。它与 `ImageGallerySchemaTests` 一起作为改动闸门：任何新增、删除、重命名、改类型、改唯一性/索引、改关系或改 delete rule 的操作，都是 schema 变更，而不是普通模型重构。

## 每条版本必须绑定自己的模型快照

SwiftData 的实体 checksum 由**类的形状**决定，与 `VersionedSchema` 包装无关。因此一个版本如果直接列出实时顶层类（`Photo`、`Folder`…），对该类的任何字段改动都会静默改写它的 checksum。

2026-11-18 就是由此出的事：V1–V4 同时指向同一批顶层类，给 `Photo` 加 `rawFileURL` 把四个版本的哈希一次性改掉，9 月 2 日写下的库与任何一版都对不上，启动即 `SwiftDataError.unknownDataStoreSchema`。

现在的规则：

- V1–V4 绑定 `ImageGallerySchemaV4.swift` 里的冻结快照（各有同名嵌套类）。
- V5 绑定实时顶层类，是唯一允许演进的一版。
- 每次开新版本，先把上一版冻结成快照，再让新版指向实时类。

## 禁止操作

- 不修改 V1–V5 的 `models` 列表、版本号或迁移顺序。
- 不修改 `ImageGallerySchemaV4.swift` 里任何存储属性、关系、唯一性或 delete rule；它同时承载 V1–V4 四个版本的形状。
- 不把任何已发布版本的 `models` 指回实时顶层类。
- 不为了“补齐历史”修改旧 schema 的模型定义。已发布 store 的 checksum 和实体映射必须保持稳定。
- 不依赖“当前 `@Model` 多几个字段，SwiftData 应该会容忍”的隐式迁移行为。
- 不在 production store 上首次验证 custom migration。

## 下一次持久化模型变更（V6）

1. 在任何 V6 模型修改发生前，先把 V5 的实时类冻结成 `ImageGallerySchemaV5` 内部快照，并让 V5 的 `models` 指向快照；确认 V5 store 仍能打开。
2. 使用冻结后的 V5 代码生成并保存磁盘型 fixture（含照片、文件夹、标签、回收站、智能文件夹、元数据、多相簿关系、`rawFileURL`）。
3. 新增独立的 V6 `VersionedSchema`，不得回改 V1–V5 的版本号、模型清单或迁移阶段。
4. 只在 V6 模型中加入目标字段或关系，并为新增非 optional 字段提供可迁移的默认值或迁移转换。
5. 在 `ImageGalleryMigrationPlan` 追加一个 V5 → V6 stage；每个 stage 只迁移相邻版本。
6. 在与发布版本一致的 macOS/Xcode 组合上运行升级测试；测试成功后才将 `ImageGalleryCurrentSchema` 切到 V6。

## 失败策略

`PersistentStoreBootstrap.openCurrentStore` 不会删除、移动或重置 store。迁移无法打开时，应向用户显示数据库路径并允许重试或退出；恢复工具必须是单独、显式且可备份的操作。

## 发布核对

- [ ] V1–V5 schema 未变（含 `ImageGallerySchemaV4.swift` 快照）。
- [ ] 已发布版本的 `models` 未指向实时顶层类。
- [ ] 新 schema 有独立模型快照和新版本号，`ImageGalleryCurrentSchema` 已切换。
- [ ] migration plan 仅新增相邻阶段。
- [ ] 磁盘 fixture 升级、关系完整性和失败恢复测试通过。
- [ ] 已保留升级前 store 备份，并记录 Xcode/macOS 验证版本。
- [ ] `ImageGalleryLibraryFormat.readableBackupSchemaVersions` 仍接受上一个发布版本的备份包。
