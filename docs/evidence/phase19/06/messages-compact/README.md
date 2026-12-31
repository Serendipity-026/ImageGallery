# 消息面板精简

简体中文 · macOS 隔离图库 · [上一版](../messages/README.md) · [检查记录](checks.txt)

- 进度、错误或可撤销的结果直接放在标题下方。没有当前操作时直接显示导入历史。只有一条历史时只留「清除历史」，多条时保留逐条清除。
- 导入摘要、时间和展开箭头共用一行。点击整行展开或收起，保留键盘和辅助功能的展开状态。今天显示时分，同年其他日期增加月日，跨年增加年份。悬停时间可读完整日期。
- 实际只改动一项时直接列出文件名。多项通过「涉及文件」展开。失败原因末尾若重复同一文件名，界面只显示一次，原始记录保持完整。
- 失败记录保留本地重选和可用的单项重试。清除历史只清除报告，撤销仍指向原操作。

## 验收范围

检查简体中文的隔离图库。撤销后原按钮会离开视图，面板在展示期间接收其窗口和父窗口的 Esc，关闭后移除监听。复测原选区继续评分、查看器缩放后重新打开、清除记录后撤销、部分失败重选与取消。实窗样本取自当日导入，未修改系统日期进行跨年实测。

## 新旧对照

| 场景 | 上一版 | 精简版 |
| --- | --- | --- |
| 删除后可撤销 | [浅色](../messages/light-material-messages.png) | [直接显示文件名](light-material-messages.png) |
| 混选评分 | [展开后核对](../messages/safety-batch.png) | [仅改一项](safety-batch.png) · [改动两项](safety-multiple.png) |
| 单条记录 | [成功](../messages/safety-import.png) | [点整行查看明细](safety-import.png) |
| 部分失败 | [重选](../messages/risk-import.png) | [保留原因与恢复入口](risk-import.png) |
| 清空历史 | [空状态](../messages/panel-empty.png) | [空状态](panel-empty.png) |
| 减少动态效果 | [当前操作](../messages/async-reduced-messages.png) | [当前操作](async-reduced-messages.png) |
