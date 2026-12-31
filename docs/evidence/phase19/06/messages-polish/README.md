# 消息面板细节

简体中文 · macOS Debug 隔离图库 · [上一版](../messages-compact/README.md) · [验收摘录](checks.txt)

## 排版和操作

- 标题沿用详情面板字号。当前结果使用中等字重，导入记录使用同字号常规字重。文件名比时间、原因和状态说明大一级。时间保留等宽数字。
- 当前结果行以 28 点为最小高度，图标、文字首行与操作区在单行时居中对齐。历史摘要保留 24 点最小高度，右侧箭头与关闭按钮对齐。多行结果自然换行。
- 消息内的操作按钮使用 24 点高的可见边框、6 点圆角，点击范围至少 48 × 28 点。保留悬停、按压、键盘焦点和禁用反馈。设置表单和独立浮层继续使用原尺寸。
- 普通提示和成功图标混入次级文字色，警告图标只做轻微调整。错误色及增强对比度下的图标保持原色。每条结果保留文字说明。

## 实窗样本

| 场景 | 上一版 | 本轮 |
| --- | --- | --- |
| 单项变更 | [深色](../messages-compact/safety-batch.png) | [当前结果与历史](safety-batch.png) |
| 多项变更 | [展开选区](../messages-compact/safety-multiple.png) | [文件行距与展开箭头](safety-multiple.png) |
| 移到最近删除 | [浅色](../messages-compact/light-material-messages.png) | [浅色](light-material-messages.png) · [深色增强对比度](dark-contrast-messages.png) |
| 部分失败 | [重选入口](../messages-compact/risk-import.png) | [失败原因与重选入口](risk-import.png) |
| 历史与空状态 | [单条明细](../messages-compact/safety-import.png) | [单条明细](safety-import.png) · [清空历史](panel-empty.png) |

实窗测试对撤销按钮检查最小点击尺寸，并核对它与关闭按钮的垂直中心偏差不超过 1 点。导入、撤销和重选沿用原有操作路径。

[长文件名](safety-long-name.png)在中间截断，保留开头和扩展名。重命名、移到最近删除、在消息面板撤销后，测试核对恢复文件的完整名称。[减少动态效果](async-reduced-messages.png)下验证重新打开面板及撤销。未单独截取存储错误和网络重试的实窗样本。
