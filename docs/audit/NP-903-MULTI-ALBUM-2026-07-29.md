# NP-903 多相簿关系与批量归档

> 日期：2026-07-29<br>
> Schema：V4<br>
> 状态：Done

## 1. 数据模型与迁移

- 新增独立 `PhotoAlbumMembership` 关系实体，以 `(photoID, albumID)` 的稳定复合标识保证同一关系不重复。
- V1–V3 的 `Photo` / `Folder` 已发布结构保持冻结；V4 只追加关系实体，避免修改历史实体校验和。
- V3 → V4 使用轻量迁移；启动后把旧 `Photo.folder` 单归属幂等回填为成员关系。
- 回填同时清除照片或相簿端点已经消失的孤立关系。
- 删除相簿时同步删除其成员关系，不删除照片；删除主兼容归属时选择剩余相簿作为兼容提示。
- 新导入和固定性能 fixture 直接写入成员关系，不依赖下次启动补偿。

## 2. 交互与信息架构

- “加入相簿”改为非破坏性追加，不再从其他相簿移走照片。
- 网格上下文菜单和 App 菜单使用同一批量关系动作。
- 未加入、部分加入、全部加入分别显示 off、mixed、on 状态；选择已全部加入的相簿会移出，其他状态会补齐加入。
- 批量加入和移出均支持撤销/重做，保存失败进入统一错误通道。
- 相簿侧栏计数、相簿筛选、待整理、智能相簿筛选和搜索均读取 V4 多相簿关系。
- Viewer Inspector 会列出照片所属的全部相簿。

## 3. 数据安全覆盖

- V3 持久化 store 原位升级到 V4，并验证照片、相簿和旧关系保留。
- 旧关系回填可重复执行且不会生成重复记录。
- 同一照片可加入多个相簿；移出一个相簿不会影响其他相簿。
- 删除相簿只移除关系，不删除照片。
- 关系缓存由 SwiftData 查询快照驱动，变更后统一失效筛选、计数和选择缓存。

## 4. 验收结果

- 定向 schema、迁移、关系、筛选、搜索、菜单和 Inspector 测试：通过。
- 完整单元测试：919 通过、1 项按既有人工发布验证合同跳过、0 失败。
- Debug build：通过。
- Release build：通过。
- Static / i18n / String Catalog：通过。
- 既有完整 UI 测试：41/41 通过。
- 新增多相簿 UI 测试：1/1 通过；同一照片加入两个相簿后，在两个相簿中均可见。

长期结果包：

- `/tmp/ImageGallery-NP903-Directed3.xcresult`
- `/tmp/ImageGallery-NP903-Directed4.xcresult`
- `/tmp/ImageGallery-NP903-MigrationRetry.xcresult`
- `/tmp/ImageGallery-NP903-UnitFinal.xcresult`
- `/tmp/ImageGallery-NP903-UI.xcresult`
- `/tmp/ImageGallery-NP903-MultiAlbumUI-pass.sNHXQW/result.xcresult`
