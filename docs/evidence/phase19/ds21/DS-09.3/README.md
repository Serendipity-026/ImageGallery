# DS-09.3 · 风险与恢复

2026-12-25 · macOS 隔离图库。所有删除、恢复和撤销都针对测试素材。确认按钮直接写明操作，失败提示说明失败的步骤并保留错误原因。

## 确认和后果

| 操作 | 作用范围 | 取消、完成与恢复 |
|---|---|---|
| [移到最近删除](delete.png) | 当前结果中的选中素材。标题按可见选中项计数，正文显示设置中的保留天数 | Return 不提交，Esc 保留原素材。确认后可从[消息撤销](messages.png)，也能从最近删除恢复 |
| [恢复选中](restore.png) | 最近删除中的可见选中项 | 恢复后返回图库。撤销恢复会把同一批素材移回最近删除 |
| [永久删除所选](risk-selected.png) | 最近删除中选中的素材，标题显示数量 | Return 不提交。确认后无法撤销，旧撤销动作不能作用于后续编辑 |
| [清空最近删除](risk-all.png) | 最近删除中的所有素材，含当前视图外的素材 | Esc 保留素材，再次确认后永久删除。没有可用的恢复入口 |

删除过程中，暂存失败或数据库保存失败走回滚路径。记录删除成功而文件清理未完成时，单独提示有文件待清理。单元测试覆盖部分失败、未保存的编辑和清理失败。筛选后重新读取可见集合再查选择缓存，防止确认数量仍沿用上一组结果。

## 失败与下一步

- **本地导入**　用一张有效图片和一个无效 PNG 验证[混合结果](risk-import.png)。展开详情显示文件名及原因。重新选择文件直接打开系统面板，绕过默认目录。取消后保留原报告和已成功导入的一项。用户可自行选择需要重新导入的文件。
- **网页与网络图片**　网络图片按失败条目重试，重新提交该条请求。成功、跳过、取消均不携带重试请求。网页链接保存失败提示回到浏览器重新收藏。网页报告不提供本地文件重选入口。网络请求使用测试替身，未向真实网站重发。
- **播放**　注入[播放失败](error.png)，点击重试后[加载中](loading.png)隐藏重试按钮并禁用播放，恢复后[可以播放](ready.png)。未播放音频。
- **操作失败**　移入、恢复、永久删除、清空、清理过期素材、处理重复项分开提示。批量重命名失败使用独立提示。清除导入历史不移除当前可执行的撤销，重新打开消息仍可撤销一次。

## 复测

[测试记录](checks.txt) · [失败导入](../../../../../ImageGalleryUITests/Import/ImportTest.swift) · [删除与恢复](../../../../../ImageGalleryUITests/Organization/RecycleBinTest.swift) · [操作范围](../../../../../ImageGalleryTests/Presentation/Content/ContentViewModelRecycleBinTests.swift)

联合回归通过 168 项单元测试和 8 项界面测试。核对 28 个相关文案键的简中、繁中和英文编译值与占位符。在简中主窗口执行点击和键盘操作。网络图片的单条重试范围由请求构造与混合结果单元测试核对。三语资源检查不覆盖繁中及英文实窗换行。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests/AppErrorTests \
  -only-testing:ImageGalleryTests/ContentViewModelImportTests \
  -only-testing:ImageGalleryTests/ContentViewModelRecycleBinTests \
  -only-testing:ImageGalleryTests/ContentViewModelStateTests \
  -only-testing:ImageGalleryTests/ContentViewModelToastQueueTests \
  -only-testing:ImageGalleryTests/RecycleBinServiceIntegrationTests \
  -only-testing:ImageGalleryTests/GridViewModelCacheTests \
  -only-testing:ImageGalleryTests/ContentViewModelSelectionTests \
  -only-testing:ImageGalleryUITests/RecycleBinTest \
  -only-testing:ImageGalleryUITests/AsyncFeedbackUITest \
  -only-testing:ImageGalleryUITests/UndoTest \
  -only-testing:ImageGalleryUITests/FailedImportRecoveryUITest
```
