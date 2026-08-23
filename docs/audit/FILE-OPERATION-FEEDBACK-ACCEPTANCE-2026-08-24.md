# 文件操作结果反馈验收（2026-08-24）

## 范围

- 导入完成后，结果不只停留在短暂提示：持续结果栏显示导入、跳过、失败和取消的数量，可查看逐项明细，并可直接进入待整理。
- 移入最近删除前保持明确确认；操作后可由 toast 或 Command-Z 立即撤销。恢复同样提供撤销与重做语义。
- 清空最近删除和永久删除继续要求明确确认，且不提供虚假的撤销入口。
- 导出成功后，结果提示提供“在 Finder 中显示”；该动作定位用户刚选择的导出目录，不改变原片或导出副本。

## 实现边界

- `ImportSessionBanner` 继续承载导入的持久结果、明细和“继续整理”。
- `GridViewModel` 的回收站动作继续委托既有 `RecycleBinService` 与应用自有 undo 栈；没有改变 journal、staging、补偿或 SwiftData schema。
- `ToastAction` 是独立的非破坏性结果动作，不复用“撤销”按钮，避免把 Finder 定位误表达为可回滚操作。
- 导出仍按现有规则复制文件；目标目录存在同名文件时仍使用唯一文件名，单文件失败仍走既有错误提示。

## 验证结果

| 检查 | 结果 |
| --- | --- |
| `ImageGalleryTests/ToastInfoTests` | 通过：16 项，覆盖动作反馈端点、回调执行和等价语义 |
| `ImageGalleryUITests/ImportTest/test_importResultOffersADirectPathToOrganizing` | 既有隔离 UI 回归覆盖持续导入结果与“继续整理” |
| `ImageGalleryUITests/RecycleBinTest/test_recycleBinRestore_viaSidebar` | 既有隔离 UI 回归覆盖恢复、撤销与再次恢复 |
| 静态检查与 11 项本地发布门禁 | 通过 |
| `git diff --check` | 通过 |

## 证据边界

本次对导出面板后的 Finder 定位采用可单测的动作反馈边界验证；系统的 Finder 激活本身由 macOS 提供，未在自动化测试中启动或控制 Finder。完整 UI 回归未因这一小范围反馈修改重新宣称执行。
