# 设置键清单

更新日期：2026-08-01
范围：`UserDefaultsKeys`、`UserSettings`、设置备份与迁移策略。

## 使用规则

- **active**：当前生产功能读取该值，修改会影响用户可见行为。
- **session**：恢复窗口或设置页的上次状态；不是功能偏好。
- **migration**：仅为了读入或清理旧版本的数据，不能作为新功能的持久化入口。
- **reserved**：仍可被模型、备份或测试识别，但没有生产消费者；新增 UI 不得绑定它。
- **orphan**：仅识别后清理；不得写入或放入新备份。

本轮不删除任何键、不改变 `UserDefaults` 格式，也不改变现有备份/恢复行为。删除或停写必须在一次兼容版本期后，先从备份白名单和测试隔离列表中一起移除，再执行数据迁移。

## 当前生产设置

| 状态 | 键 | 所有者与用途 |
|---|---|---|
| active | `viewModeRaw` | 主窗口默认浏览模式。 |
| active | `showSidebar` | 主窗口侧边栏可见性。 |
| active | `accentColorID` | 应用强调色。 |
| active | `trashRetentionDays` | 最近删除保留期限。 |
| active | `appearanceMode` | 外观模式。 |
| active | `thumbnailSize` | 缩略图密度。 |
| active | `sidebarSelection` | 侧边栏选择恢复。 |
| active | `sortOption` | 图库排序。 |
| active | `sidebarColumnWidth` | 侧边栏宽度恢复。 |
| active | `detailColumnWidth` | 详情检查器宽度恢复。 |
| session | `scrollAnchorPhotoID` | 返回图库时的滚动锚点；重置设置时刻意保留。 |
| active | `language` | 应用语言。 |
| active | `fontScale` | 主窗口动态字体缩放。 |
| session | `lastSettingsCategory` | 设置窗口的上次标签。 |
| active | `importLocationBookmark` | 默认导入位置的 security-scoped bookmark。 |
| active | `importLocationResolvedPath` | bookmark 的展示路径；不作为权限凭据。 |
| active | `thumbnailSpacing` | 缩略图间距。 |
| active | `thumbnailCornerRadius` | 缩略图圆角。 |
| active | `showFilename` | 缩略图文件名显示。 |
| active | `showFavoriteBadge` | 缩略图收藏标记显示。 |
| active | `thumbnailCacheQuality` | 缩略图缓存质量。 |
| active | `recentPhotos.paths` | 最近导入照片的菜单记录；独立于 `UserSettings`。 |

## 兼容与迁移键

| 状态 | 键 | 当前契约 |
|---|---|---|
| migration | `defaultImportLocation` | 旧版绝对路径。启动时尝试升级为 bookmark；失败时保留提示所需状态，不能作为新的导入权限来源。 |
| migration | `legacyMigrationFailed` | 旧导入位置升级失败的单次启动提示信号。 |
| orphan | `thumbnailLayoutMode` | 已由 `viewModeRaw` 取代，启动时清理。 |
| orphan | `asyncThumbnailCache` | 已移除的控制项，启动时清理。 |
| orphan | `autoDeduplicate` | 已移除的控制项，启动时清理。 |
| orphan | `autoGenerateThumbnails` | 已移除的控制项，启动时清理。 |
| migration | `readEXIF` | 旧值只在启动后的当前导入会话中兼容读取，随后清理。 |
| migration | `defaultTimeSource` | 同上；当前会话可使用旧值，随后清理。 |
| orphan | `copyOnImport` | 已固定为应用管理原片策略，启动时清理旧值。 |
| orphan | `keepOriginalPath` | 已固定为当前原片路径策略，启动时清理旧值。 |
| orphan | `detectMissingFiles` | 已固定为持续文件可用性扫描，启动时清理旧值。 |
| orphan | `doubleClickAction` | 预览分支移除后仅识别并清理。 |

## 预留但无生产消费者的键

| 键 | 当前来源 | 后续决策 |
|---|---|---|
| `showDetail` | 仍被 `UserSettings`、重置、备份和兼容测试读写。 | 在确认详情检查器不再需要可见性偏好后，连同测试与备份白名单单独移除。 |
| `defaultExportFormat` | 仍有 typed binding，未被导出执行路径消费。 | 未来新增导出默认值功能时再恢复为 active；否则进入下一次兼容清理。 |
| `defaultExportQuality` | 同上。 | 同上。 |

`UserDefault` 与 `OptionalUserDefault` 包装器目前没有生产使用者。它们不是持久化格式，也不应在 `@Observable` 的 `UserSettings` 中重新引入；保留与删除须作为独立内部 API 决策处理。

## 备份边界

`LibraryBackupPreferences.supportedKeys` 目前仍包含部分 migration、orphan 与 reserved 键，以便旧备份可恢复后被既有迁移策略规范化。本轮不收缩该白名单，避免改变已生成备份的恢复语义。

下一次兼容清理前需完成：

1. 确认至少一个发布周期内没有旧键写入者。
2. 将 orphan 键从备份白名单移除，并验证旧备份恢复后仍可启动。
3. 删除对应 `UserSettings` 字段、隔离测试键和迁移条目。
4. 为仍保留的 active 键补充“生产消费者”测试。
