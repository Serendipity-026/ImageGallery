# 本地文件产品审视 · 实窗与复跑

2026-12-26 · [审查报告](../../../reviews/ImageGallery-product-scope-2026-12-26.md) · [结果摘录](results.txt)

以下为独立隔离用例按任务编排的 33 张 Xcode 窗口附件。各用例重新启动应用，组与组之间没有共用资料库。图片含测试路径和本机环境状态，仅供本地评审。

## 1 · 首次进入

空库只有一个主要导入动作。打开选择器后取消，入口仍可用。复制规则不明显。

![空图库](start.png)

## 2 · 混合浏览

五种文件共享网格与列表，大小和日期对齐。空行条纹和禁用缩放组可减弱。

![五种文件](mixed-formats.png)

![列表](numeric-list.png)

## 3 · 连续查看

按方向键依次向前，再逆序返回。项目序号、播放状态和详情同步。

![图片](image-info.png)

![视频](video-info.png)

![音频](audio-info.png)

![PDF](pdf-info.png)

![Markdown](markdown-info.png)

## 4 · 搜索与筛选

两种先后顺序都能独立解除条件并保留当前范围。窄窗未显示搜索词。

![条件叠加](guidance-combined.png)

![结果恢复](guidance-restored.png)

## 5 · 单项标记

从查看器设置三星和蓝色，回到网格再转列表，状态一致。

![网格](asset-grid.png)

![列表](asset-list.png)

## 6 · 混合评分

前两项已选。网格点击第三星会清空两项，撤销恢复。批量详情则统一成三星，列表点击后两项清空。

![网格原值](mixed-before.png)

![网格点击后](mixed-grid.png)

![撤销后](mixed-undo.png)

![混合详情](mixed-panel.png)

![详情点击后](mixed-batch.png)

![列表原值](mixed-list-before.png)

![列表点击后](mixed-list-after.png)

## 7 · 混合色标

第一项红、第二项蓝。点第一项重新选红，两项都失去色标。撤销恢复。

![红蓝混选](color-before.png)

![重选红色](color-after.png)

![撤销后](color-undo.png)

## 8 · 批量操作

五种文件混选后改名并取消，再打开详情。两处仍使用照片专属措辞。另采三项同名预警。

![改名预览](formats-rename.png)

![五项详情](formats-batch.png)

![重名预警](rename-collision.png)

## 9 · 删除恢复

Return 保留确认，Esc 取消。另走移入最近删除、恢复、消息内撤销、再次恢复。

![确认](delete.png)

![恢复入口](restore.png)

![撤销入口](undo.png)

## 10 · 设置与维护

逐页检查浅色窗口。图库和查看重复显示全局高级开关，浏览器和 AI 页可减少初始说明。

![通用](general.png)

![图库](library.png)

![查看](viewing.png)

![AI 与智能分析](intelligence.png)

![浏览器](browser.png)

## 验证方法

12 个项目 UI 用例通过，另有 5 个诊断用例运行完成。诊断记录当前行为，执行成功不代表混合选择符合设计。Swift Testing 报告 166 套、1339 项，XCTest 单元测试 21 项，零失败。Time Machine 属性一项按已有条件跳过，待签名版人工验证。

从 Git 根目录运行。复跑诊断时在临时工作副本内将 [多选与空库](ProductScopeProbe.swift.txt) 和 [多格式与设置](ProductMediaProbe.swift.txt) 复制进 ImageGalleryUITests/Library 并去掉 .txt 后缀。两个文件只在测试目标临时参与构建。本轮分三次运行，以下合并列出选择器。用 Xcode 打开测试报告查看附件，输出中搜索 SCOPE| 查看评分、辅助功能动作和色标结果。

```bash
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/MixedViewerSequenceTests/test_listMetadataColumnsStayAlignedAcrossMedia \
  -only-testing:ImageGalleryUITests/MixedViewerSequenceTests/test_forwardPlayingAndBackwardPausedKeepInspectorInSync \
  -only-testing:ImageGalleryUITests/EmptyImportGuidanceUITest \
  -only-testing:ImageGalleryUITests/EmptyResultsGuidanceUITest \
  -only-testing:ImageGalleryUITests/BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer \
  -only-testing:ImageGalleryUITests/RenamePreviewUITest \
  -only-testing:ImageGalleryUITests/RecycleBinTest/test_deleteConfirmationEscapeKeepsPhoto \
  -only-testing:ImageGalleryUITests/RecycleBinTest/test_recycleBinRestore_viaSidebar \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest/testViewerRatingAndColorRoundTripToGrid \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_settingsInformationArchitectureKeepsEachTabFocused \
  -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest/test_backupAndRestoreActionsAreAvailableInLibrarySettings \
  -only-testing:ImageGalleryUITests/AISettingsUITest \
  -only-testing:ImageGalleryUITests/ProductScopeProbe \
  -only-testing:ImageGalleryUITests/ProductStartProbe \
  -only-testing:ImageGalleryUITests/ProductMediaProbe \
  -only-testing:ImageGalleryUITests/ProductPrefsProbe
```
