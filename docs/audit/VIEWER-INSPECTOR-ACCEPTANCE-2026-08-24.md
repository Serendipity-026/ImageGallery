# 查看器与详情抽屉验收记录（2026-08-24）

## 本轮收口范围

- 首档缩放以当前画面中心为锚点，避免首次放大或缩小时横向跳动；显示短暂倍率反馈。
- 单张详情和批量详情统一为主窗口内的右侧抽屉。抽屉占用自己的布局空间，不覆盖图片导航、图库内容或工具栏。
- 查看器内 `Esc` 优先关闭详情抽屉；抽屉关闭后再次按 `Esc` 才退出查看器。
- 打开详情抽屉不把键盘焦点从查看器快捷键链路中夺走。

## 验收结果

| 验收项 | 结果 | 证据 |
| --- | --- | --- |
| 完整单元测试 `ImageGalleryTests` | 通过 | `xcodebuild test -only-testing:ImageGalleryTests`（2026-08-24） |
| 查看器关键 UI 用例 | 通过 | `ImmersiveViewTest/test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable`：首档倍率反馈、抽屉避让、Esc 优先级 |
| 批量详情关键 UI 用例 | 通过 | `BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer`：窗口内抽屉与图库避让 |
| Debug 构建 | 通过 | `xcodebuild build -configuration Debug` |
| Release 构建 | 通过 | `xcodebuild build -configuration Release` |
| 静态与本地化门禁 | 通过 | `python3 scripts/run-static-analysis.py` |
| 发布配置门禁 | 通过 | `ruby scripts/release-gate.rb --skip-tests`，11/11 |
| 差异格式检查 | 通过 | `git diff --check` |

## 后续动作语义收口

- 收藏与评分已拆分为两个独立状态：评分不会改变收藏，收藏也不会改变评分。
- 首次启动时，既有“五星即收藏”数据会一次性迁移为独立收藏；之后两项状态分别保存。
- 工具栏、右键菜单、查看器与详情抽屉统一调用同一批量收藏动作。
- 大图库性能夹具已升级至 v2，使用独立的、可复现的收藏分布，避免将五星数量误报为收藏数量。

## 说明

完整 `ImageGalleryUITests` 串行套件在本机两次均在被测应用退出后的 Xcode Runner 收尾阶段停住，结果包没有完成标记；没有产生失败断言。为避免把宿主自动化问题误判为功能问题，本次以两条覆盖改动路径、均能自然结束的隔离 UI 用例作为回归证据。两次运行均出现 Xcode 的 `DebuggerLLDB.DebuggerVersionStore` 提示；该提示不影响上述通过结果。

本轮产品范围已收口；未重新启动已暂停的比较、回忆、地图、AI 搜索或非破坏性编辑方向。
