# SwiftData Schema 与迁移策略

## 当前发布基线

`ImageGallerySchemaV1` 与 `ImageGallerySchemaV2` 是已经发布过的 schema 历史，必须视为不可变。当前应用以 V2 打开数据库，唯一已声明的迁移是 V1 → V2 的 lightweight migration（新增 `SmartFolder`）。

现有模型中，持久化字段的审核清单位于 `ImageGallerySchemaContract.v2Entities`。它与 `ImageGallerySchemaTests` 一起作为改动闸门：任何新增、删除、重命名、改类型、改唯一性/索引、改关系或改 delete rule 的操作，都是 schema 变更，而不是普通模型重构。

## 禁止操作

- 不修改 V1/V2 的 `models` 列表、版本号或迁移顺序。
- 不为了“补齐历史”修改旧 schema 的模型定义。已发布 store 的 checksum 和实体映射必须保持稳定。
- 不依赖“当前 `@Model` 多几个字段，SwiftData 应该会容忍”的隐式迁移行为。
- 不在 production store 上首次验证 custom migration。

## 下一次持久化模型变更（V3）

1. 先复制并冻结 V2 的独立历史快照；新版本使用一套独立的 `@Model` 类型，避免重复 version checksum。
2. 只在 V3 模型中加入目标字段或关系，并为新增非 optional 字段提供可迁移的默认值或迁移转换。
3. 在 `ImageGalleryMigrationPlan` 追加一个 V2 → V3 stage；每个 stage 只迁移相邻版本。
4. 建立磁盘型（非内存）fixture：至少覆盖空库、含照片/文件夹/标签关系、回收站照片、智能文件夹和损坏/权限失败时的只读恢复行为。
5. 在与发布版本一致的 macOS/Xcode 组合上运行升级测试；测试成功后才将 App 默认 schema 切到 V3。

## 失败策略

`ImageGalleryApp.openPersistentContainer` 不会删除、移动或重置 store。迁移无法打开时，应向用户显示数据库路径并允许重试或退出；恢复工具必须是单独、显式且可备份的操作。

## 发布核对

- [ ] 旧 schema 未变。
- [ ] 新 schema 有独立模型快照和新版本号。
- [ ] migration plan 仅新增相邻阶段。
- [ ] 磁盘 fixture 升级、关系完整性和失败恢复测试通过。
- [ ] 已保留升级前 store 备份，并记录 Xcode/macOS 验证版本。
