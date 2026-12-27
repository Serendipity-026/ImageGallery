# ImageGallery 核心术语

菜单、按钮、提示、设置与辅助功能名称共用下表。每行最后一列列出须逐字一致的资源键。英文标题按语境使用单复数，句中允许调整大小写。省略号用于后续还需选择或确认的入口。

- **素材与图片**　混合媒体集合用「素材／素材／item」，图片专属操作可用「图片／圖片／image」。图库指当前资料集合，应用名称仍为 ImageGallery。
- **批量操作**　所选集合用「所选素材」，操作直接改变文件名时用「重命名 5 个文件」。同一操作的预览、结果、撤销和辅助功能提示沿用同一计量对象。尺寸只在所有所选素材均适用时显示。
- **项目与智能项目**　手动加入项目，智能项目保存筛选条件。项目文件夹只整理项目层级。代码中的 Album、SmartFolder 保留原名，用户界面按产品概念命名。
- **详情与信息**　素材面板叫「详情」，系统信息、应用信息和错误详情按各自对象命名。色标与文字标签分开。
- **日期**　素材日期可来自拍摄元数据、文件时间、导入或手动编辑。拍摄时间排序缺少拍摄值时回退到导入时间。导入日期筛选只指进入图库的时间。
- **恢复与撤销**　「最近删除」指应用内暂存区。按钮用短名，句中可以加引号。恢复选中针对其中的素材，撤销针对一次操作，从备份恢复针对整个图库。永久删除必须明示后果。


## 图库与整理

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 图库 | 圖庫 | Library | `termLibrary` `sidebarLibrary` `sidebarSectionBrowse` `settingsCategoryLibrary` |
| 全部素材 | 全部素材 | All Items | `sidebarAllMedia` `gridViewTitleAll` |
| 项目 | 專案 | Projects | `sidebarSectionAlbums` `searchProjects` |
| 全部项目 | 全部專案 | All Projects | `sidebarAllAlbums` `allAlbumsTitle` |
| 智能项目 | 智慧型專案 | Smart Projects | `sidebarSectionSmartFolders` |
| 文件夹 | 資料夾 | Folder | `filterCategoryFolder` `inspectorLabelFolder` `settingsImportLocationLabel` |
| 标签 | 標籤 | Tags | `sidebarSectionTags` `inspectorLabelTags` `tagLabel` |
| 评分 | 評分 | Rating | `filterCategoryRating` `inspectorLabelRating` `ratingCategory` `tableColumnRating` |
| 色标 | 色標 | Color Label | `tableColumnColorLabel` `colorLabel` |
| 备注 | 備註 | Note | `inspectorLabelNote` |
| 待整理 | 待整理 | Unfiled | `sidebarUnfiled` |
| 重复项 | 重複項目 | Duplicates | `sidebarDuplicates` |
| 最近删除 | 最近刪除 | Recently Deleted | `termRecycleBin` `sidebarRecentlyDeleted` `sidebarSectionRecycleBin` `settingsCategoryTrash` |
| 整理 | 整理 | Organize | `inspectorSectionAlbum` `sidebarSectionOrganize` `shortcutsSectionOrganize` |
| 消息 | 訊息 | Messages | `messageCenterTitle` |

## 浏览与查看

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 网格 | 網格 | Grid | `viewModeGrid` `layoutModeSquareFit` |
| 列表 | 列表 | List | `viewModeList` `layoutModeList` |
| 详情 | 詳細資訊 | Details | `toolbarInspectorLabel` |
| 显示详情 | 顯示詳細資訊 | Show Details | `contextMenuShowInfo` |
| 切换详情面板 | 切換詳細資訊面板 | Toggle Details Panel | `shortcutsToggleDetail` `shortcutsToggleInfo` |
| 关闭详情面板 | 關閉詳細資訊面板 | Close Details Panel | `inspectorCloseLabel` |
| 显示 / 隐藏详情面板 (I) | 顯示 / 隱藏詳細資訊面板 (I) | Show / Hide Details Panel (I) | `toolbarInspectorHelpPhoto` `inspectorHelpToggle` |
| 文件名 | 檔案名 | Filename | `inspectorLabelFilename` `sortCategoryFilename` |
| 文件类型 | 檔案類型 | File Type | `tableColumnFileType` `sidebarMediaTypes` `searchFileType` |
| 素材日期 | 素材日期 | Date | `inspectorMaterialDate` |
| 拍摄时间 | 拍攝時間 | Date Captured | `sortCategoryImportTime` `inspectorLabelTakenAt` |
| 导入时间 | 匯入時間 | Import Date | `settingsImportTimeSourceImportedAt` `inspectorLabelImported` |

## 菜单、按钮与快捷操作

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 导入 | 匯入 | Import | `toolbarImport` `toolbarImportLabel` `a11yToolbarImport` `settingsImportTitle` |
| 导入文件夹… | 匯入資料夾… | Import Folder… | `menuImportFolder` |
| 导出 | 匯出 | Export | `toolbarExport` `toolbarExportLabel` `exportPanelPrompt` `a11yToolbarExport` `settingsExportTitle` |
| 导出… | 匯出… | Export… | `menuExport` |
| 打开 | 開啟 | Open | `contextMenuOpen` |
| 分享 | 分享 | Share | `contextMenuShare` `toolbarShareLabel` `a11yToolbarShare` |
| 在 Finder 中显示 | 在 Finder 中顯示 | Reveal in Finder | `revealInFinder` `detailShowInFinder` `immersiveRevealInFinder` `settingsOpenDataFolderButton` |
| 搜索 | 搜尋 | Search | `menuSearch` `search` |
| 筛选 | 篩選 | Filter | `filter` `toolbarFilterLabel` `a11yToolbarFilter` |
| 排序 | 排序 | Sort | `settingsSortLabel` `a11yToolbarSort` |
| 全选 | 全選 | Select All | `menuSelectAll` |
| 取消全选 | 取消全選 | Deselect All | `menuDeselectAll` |
| 新建项目 | 新增專案 | New Project | `menuNewAlbum` `newAlbum` |
| 加入项目 | 加入專案 | Add to Project | `addToAlbum` |
| 重命名项目 | 重新命名專案 | Rename Project | `renameAlbum` |
| 删除项目 | 刪除專案 | Delete Project | `deleteAlbum` |
| 新建智能项目 | 新增智慧型專案 | New Smart Project | `sidebarNewSmartFolder` `smartFolderSheetTitle` |
| 重命名智能项目 | 重新命名智慧型專案 | Rename Smart Project | `renameSmartFolder` |
| 删除智能项目 | 刪除智慧型專案 | Delete Smart Project | `deleteSmartFolder` `sidebarDeleteSmartFolder` |
| 新建标签 | 新增標籤 | New Tag | `newTag` |
| 添加标签 | 加入標籤 | Add Tag | `photoAddTag` `addTag` |
| 重命名 | 重新命名 | Rename | `rename` `folderRename` `photoRename` `smartFolderRename` |
| 保存 | 儲存 | Save | `albumSheetSave` |
| 取消 | 取消 | Cancel | `cancel` `importProgressCancel` `markupSheetCancel` `settingsCancelBackup` |
| 重试 | 重試 | Retry | `mediaPlaybackRetry` `immersiveRetry` `libraryHealthRetry` `storageRetry` `settingsBrowserInstallRetryAction` |
| 撤销 | 復原 | Undo | `undo` `shortcutsUndo` |

## 删除与恢复

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 删除 | 刪除 | Delete | `delete` `toolbarDeleteLabel` `a11yToolbarDelete` `folderDelete` `tagDelete` `smartFolderDelete` |
| 移到最近删除 | 移到最近刪除 | Move to Recently Deleted | `toolbarMoveToRecycleBin` |
| 移到「最近删除」 | 移到「最近刪除」 | Move to Recently Deleted | `shortcutsMoveToRecycleBin` |
| 恢复选中 | 復原所選項目 | Restore Selected | `restoreSelected` |
| 永久删除选中 | 永久刪除所選項目 | Permanently Delete Selected | `permanentlyDeleteSelected` |
| 永久删除 | 永久刪除 | Delete Permanently | `settingsEmptyTrashConfirmAction` |
| 清空「最近删除」 | 清空「最近刪除」 | Empty Recently Deleted | `settingsEmptyTrashTitle` |
| 清空「最近删除」… | 清空「最近刪除」… | Empty Recently Deleted… | `menuEmptyTrash` |
| 清空「最近删除」？ | 清空「最近刪除」？ | Empty Recently Deleted? | `settingsEmptyTrashConfirmTitle` `emptyRecycleBinConfirmTitle` |
| 永久删除「最近删除」中的所有素材，无法撤销 | 永久刪除「最近刪除」中的所有素材，無法復原 | Permanently delete all items in Recently Deleted. This cannot be undone. | `settingsEmptyTrashTooltip` `menuEmptyTrashTooltip` `emptyRecycleBinHelp` |

## 设置与缩略图

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 设置 | 設定 | Settings | `settingsTitle` `shortcutsOpenSettings` |
| 查看 | 檢視 | Viewing | `settingsCategoryViewing` |
| 缩略图布局 | 縮圖版面 | Thumbnail Layout | `settingsGroupThumbnails` `settingsLayoutTitle` |
| 默认缩略图大小 | 預設縮圖大小 | Default Thumbnail Size | `settingsThumbnailRowHeightTitle` |
| 缩略图间距 | 縮圖間距 | Thumbnail Spacing | `settingsThumbnailSpacingTitle` |
| 缩略图圆角 | 縮圖圓角 | Thumbnail Corner Radius | `settingsThumbnailCornerRadiusTitle` |
| 导入时生成缩略图 | 匯入時產生縮圖 | Generate Thumbnails During Import | `settingsImportAutoGenerateTitle` `settingsAutoThumbnailsLabel` |
| 备份与恢复 | 備份與復原 | Backup and Restore | `settingsBackupTitle` |
| 从备份恢复图库 | 從備份復原圖庫 | Restore library from backup | `settingsRestoreRowTitle` |

## 提示与操作反馈

下表保留资源中的变量。%lld 表示数量或天数，%@ 表示项目名称。

| 简体中文 | 繁體中文 | English | 资源键 |
|---|---|---|---|
| 智能项目名称 | 智慧型專案名稱 | Smart project name | `smartFolderNamePlaceholder` |
| 智能项目保存筛选条件，不包含当前搜索词或侧边栏范围。 | 智慧型專案儲存篩選條件，不包含目前搜尋詞或側邊欄範圍。 | Smart projects save filter conditions without the current search text or sidebar scope. | `smartFolderExcludesSearch` |
| 已将 %lld 项素材加入项目 %@ | 已將 %lld 項素材加入專案 %@ | Added %lld items to project %@ | `toastAddedToAlbum` |
| 已将 %lld 项素材移出项目 %@ | 已將 %lld 項素材移出專案 %@ | Removed %lld items from project %@ | `toastRemovedFromAlbum` |
| 检查各组保留建议并处理重复素材 | 檢查各組保留建議並處理重複素材 | Review which items to keep in each group of duplicates | `toolbarMergeDuplicatesHelp` |
| 逐组确认保留项。移到「最近删除」的素材将在 %@后永久删除。 | 逐組確認保留項目。移到「最近刪除」的素材將在 %@後永久刪除。 | Choose what to keep in each group. Items moved to Recently Deleted are permanently deleted after %@. | `duplicatesExplanation` |
| 已移到「最近删除」（%@后永久删除） | 已移到「最近刪除」（%@後永久刪除） | Moved to Recently Deleted. Items will be permanently deleted in %@. | `movedToRecycleBin` |
| 已将 %lld 项素材移到「最近删除」 | 已將 %lld 項素材移到「最近刪除」 | Moved %lld items to Recently Deleted | `toastMovedToRecycleBinCount` |
| 「最近删除」中有 %lld 项素材 | 「最近刪除」中有 %lld 項素材 | %lld items in Recently Deleted | `recycleBinCount` |
| 已恢复 %lld 项素材 | 已復原 %lld 項素材 | Restored %lld items | `restoredShort` |
| 已永久删除 %lld 项素材 | 已永久刪除 %lld 項素材 | Permanently deleted %lld items | `permanentlyDeleted` `recycledBinEmptied` |
| 缩略图选项仅在网格视图中生效。 | 縮圖選項僅在網格檢視中生效。 | Thumbnail settings apply only in Grid view. | `settingsGridOnlyNote` |
| 调整缩略图圆角，不改变缩略图大小或点击区域。 | 調整縮圖圓角，不會改變縮圖大小或點按區域。 | Adjust thumbnail corners without changing the thumbnail size or click area. | `settingsThumbnailCornerRadiusSubtitle` |
