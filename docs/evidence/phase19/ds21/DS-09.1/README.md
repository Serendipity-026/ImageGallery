# DS-09.1 · 术语表

2026-12-24 · [简中、繁中、英文核心术语](../../../../design/terminology.md)按界面含义归组，覆盖 85 行、156 个资源键。名称与操作按用途区分，保留存储字段、资源键和辅助功能标识。

| 场景 | 统一结果 | 核对入口 |
|---|---|---|
| 浏览 | 图库、全部素材、项目、智能项目与文件夹分别命名。繁中项目统一为「專案」 | 侧栏、搜索、筛选、创建与重命名 |
| 整理 | 色标与标签分开，加入和移出项目使用素材计数。重复项保留建议需要逐组确认 | 列表、详情、菜单与提示 |
| 查看 | 显示详情、详情面板和 Details 指向同一面板 | 素材右键菜单、工具栏、快捷键说明 |
| 导入导出 | 繁中使用「匯入」「匯出」 | 菜单、导出面板、按钮和设置 |
| 偏好 | 缩略图间距和缩略图圆角直接指明作用对象 | 设置中的查看页与说明 |
| 删除 | 应用内暂存区统一为「最近删除」「最近刪除」「Recently Deleted」 | 侧栏、菜单、保留期设置、操作反馈 |

单项删除提示原来把第一个格式参数当作天数，调用方传入的是数量 1。现在仅传保留天数，覆盖 7 天与 30 天两种情况。未改变删除、恢复和到期清理策略。

## 验证

[术语检查脚本](../../../../../scripts/terminology-audit.py)逐键比较术语表、字符串目录和指定应用包内的三语资源。首轮发现 70 个核心简中键处于 new 状态，Xcode 未写入编译资源。核对源文案和备用值并确认状态后，468 个语言值全部一致。另用现有目录检查核对生产代码中的直接本地化引用。

[定向回归记录](checks.txt)覆盖 51 项单元测试和 5 项简中界面测试，包括新建智能项目标题与提交、空分组隐藏、素材菜单、设置导航、最近删除与恢复。繁中和英文核对到编译资源层，未逐窗验证排版。复数、长文案和快捷键的专项复测留在 DS-09.4。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-terms -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/ContentViewModelRecycleBinTests \
  -only-testing:ImageGalleryTests/SmartFolderCreateTests \
  -only-testing:ImageGalleryUITests/SmartFolderTest \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_smartFolderFormHasTitleAndCreatesFromFilter \
  -only-testing:ImageGalleryUITests/ImportTest/test_photoContextMenuExposesSharedActionsAndFavoriteState \
  -only-testing:ImageGalleryUITests/RecycleBinTest/test_recycleBinRestore_viaSidebar \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused \
  -only-testing:ImageGalleryTests/SortOptionTests
python3 scripts/localization-catalog-audit.py --check
python3 scripts/terminology-audit.py --app /tmp/ig-terms/Build/Products/Debug/ImageGallery.app
```
