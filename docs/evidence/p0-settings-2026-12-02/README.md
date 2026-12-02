# 设置页 P0 修复实拍

- 日期：2026-12-02
- 构建：/tmp/ig-p0-dd（app build / build-for-testing 均通过）
- 窗口：820×600，设置窗口

| 文件 | 内容 |
|---|---|
| `settings-general-light.webp` | 浅色通用；主按钮/分段白字压深，侧栏为轻棕 + 近黑字，无焦点条 |
| `settings-general-dark.webp` | 深色通用；同上，深色分段为深棕白字 |
| `settings-sidebar-keyboard-light.webp` | 浅色图库；Tab 进入侧栏后，当前行左侧近黑 2pt 焦点条 |
| `settings-sidebar-keyboard-dark.webp` | 深色查看；当前行左侧近白 2pt 焦点条 |
| `settings-browser-light.webp` | 浅色浏览器；Safari 状态文字为墨色，彩色图标保留 |
| `settings-browser-dark.webp` | 深色浏览器；已启用状态文字为白色，绿色勾保留，焦点条可见 |
| `p0-overview.webp` | 以上六张的 2×3 总览 |

未覆盖：
- 窗口失焦时焦点条隐藏：CUA 切换 Finder 后截窗口报 `NATIVE_ERROR: Accessibility resolve window ID failed with error -25201`，未取得截图。
- 安装指引 sheet 内部主按钮：此前只拍到变暗父窗口。
- 单元测试执行：`xcodebuild test-without-building` 被沙箱 PTY 阻断（`Pseudo Terminal Setup Error ... Operation not permitted`，EXIT 65）。
