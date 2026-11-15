# NP-1403 工具栏与上下文动作收口验收

日期：2026-09-13

## 交付内容

- Library 工具栏仅保留搜索、视图、缩放、筛选和排序等浏览动作；窄窗口继续由原生 overflow 接管低频浏览动作。
- 批量动作不再以一排禁用按钮常驻工具栏；收藏、评分、标签、相簿、信息和删除统一由照片右键菜单及应用菜单提供。
- 选中数量移至原生窗口标题的副标题；选中时显示“已选 N 张”，清空选择后自动移除，不改变照片网格锚点。

## 验证

- `BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer`：通过。验证标题选中数量、右键菜单的收藏/评分/标签/相簿/分享/删除/信息动作，以及批量信息抽屉。
- `BatchInfoInspectorUITest/test_escapeClearsTheCurrentBatchWithoutShowingAContextBar`：通过。验证 Escape 清空选择后标题数量消失，且不新增内容区上下文条。
- `SidebarGridResizeTest/test_toolbarSearchAndMoreRemainUsableAcrossMinimumWidth`：通过。验证最小宽度下搜索可见、原生 overflow 可达且不遮挡网格。
- `python3 scripts/run-static-analysis.py`：通过。
- Debug 构建：通过。

备注：一次并行测试运行出现应用辅助功能尚未加载的环境启动失败；使用隔离构建目录重跑三项检查后全部通过，未发现产品回归。
