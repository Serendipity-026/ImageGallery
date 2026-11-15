# NP-1406 Settings 紧凑布局合同验收

日期：2026-09-13

## 交付

- Settings 三页固定使用 740×480pt 内容区，最小内容区为 680×440pt；切换分类不会改变窗口尺寸。
- General、Library、View 继续共用同一 684pt 表单宽度、文字/控件列、说明最大宽度和组间节奏。
- 通用与图库页移除过大的底部留白；查看页保留实时缩略图预览，并在内容超出共享视窗时只滚动内容区。
- 原生滚动提示会在查看页显示，不再以隐藏裁切掩盖“大图查看”组；该区域也提供稳定的辅助功能标识，供键盘和 UI 自动化定位。
- 恢复默认仍位于通用页且只影响偏好；备份、恢复、健康检查与日志仍在图库页的维护/高级组，未改变其确认与安全边界。

## 验证

- `xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ImageGallery-NP1406-verified -only-testing:ImageGalleryTests/Phase6PresentationPolicyTests -only-testing:ImageGalleryUITests/LibraryBackupSettingsUITest test`
  - 通过。策略合同覆盖共享尺寸、列宽、组间距与三语言文案；真实 macOS UI 覆盖三页信息架构、重复切页尺寸稳定、图库维护入口，以及查看页通过内容区滚动到达胶片带密度。
  - 结果包：`/tmp/ImageGallery-NP1406-verified/Logs/Test/Test-ImageGallery-2026.09.13_12-10-41-+0800.xcresult`
- 视觉复核：General、Library、View 三页截图确认共享轴线与窗口高度；View 页右侧存在原生滚动提示，首屏不再静默截断后续选项。
- `xcodebuild -project ImageGallery.xcodeproj -scheme ImageGallery -configuration Debug -derivedDataPath /tmp/ImageGallery-NP1406-verified build`
  - 通过。
- `python3 scripts/run-static-analysis.py && git diff --check`
  - 通过；文档状态门禁确认下一任务为 NP-1407，且本地化目录缺失值为 0。

## 边界

- 本任务没有新增偏好项、持久化字段或维护动作，也没有把危险操作并入“恢复默认”。
- 三语言 VoiceOver、完整键盘与辅助显示矩阵仍由 NP-1408 做最终人工验收。
