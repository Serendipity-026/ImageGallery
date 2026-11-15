# NP-1402 交互合同统一：完成证据

日期：2026-09-13

## 交付范围

- 建立跨网格、列表、时间线、Viewer 与最近删除的选择、打开、焦点、菜单和确认合同，详见 [`../../../PHASE14-INTERACTION-CONTRACT-2026-09-12.md`](../../../PHASE14-INTERACTION-CONTRACT-2026-09-12.md)。
- 修复窗口级方向键导航后网格单元格未刷新键盘焦点的问题：焦点变化现在会刷新可见单元格，视觉和辅助功能状态与已移动的选择同步。
- 保持文本编辑器优先、菜单栏与上下文菜单共享动作路由，以及已有的撤销与确认边界。

## 验证结果

| 验证 | 结果 | 证据 |
|---|---:|---|
| 交互规则单元测试 | 71 通过，0 失败 | `/tmp/ImageGallery-NP1402-unit-final.xcresult` |
| 网格真实界面交互 | 1 通过，0 失败 | `/tmp/ImageGallery-NP1402-ui-grid-final.xcresult` |
| 菜单、批量取消、Viewer 退出真实界面回归 | 4 通过，0 失败 | `/tmp/ImageGallery-NP1402-ui-contract.xcresult` |

网格界面场景覆盖单击、Command/Shift 多选、空白处清除、框选与方向键焦点；其余界面场景覆盖右键菜单动作、菜单栏收藏状态、Esc 清除批量选择，以及 Viewer 的 Esc 退出。所有结果均在本机 macOS 测试目标上执行。

## 后续边界

工具栏分组和窄窗口 overflow 留给 NP-1403；Viewer 与最近删除的专属动作语义留给 NP-1405；跨语言 VoiceOver 的完整人工验收留给 NP-1408/NP-1409。
