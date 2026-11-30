# 第二批：关闭详情与模态返回后的查看器焦点恢复

日期：2026-10-21。状态：本轮局部修复及实际回归通过；第二批仍进行中，扩展功能开发保持暂停。

## 问题与实现

承接备注验收记录：备注撤销后关闭详情，或随后取消导出目录面板，焦点可能落在 NSWindow；原生 Undo/Redo 无法到达 SwiftUI 查看器，必须重新点入编辑器才生效。

修改仅限 `ImageGallery/Features/PhotoViewer/Views/PhotoDetailKeyboardHandler.swift`：

- 复用现有一像素 SwiftUI 焦点宿主，不新增全局按键拦截或 UndoManager。
- 挂载、文字编辑结束及所属窗口重新成为 key 时请求恢复；文字开始也更换任务标识，取消捕获旧状态的恢复任务。
- 请求执行时检查取消、文字编辑状态、精确所属窗口、当前 key、原有 modal/sheet 路由策略，以及 firstResponder 确实等于窗口。其他控件、文字编辑者及关联详情面板不被接管。
- 动画可能晚于状态更新任务释放 field editor，因此同时观察所属窗口 didUpdate；仅在实际空闲且 FocusState 尚未恢复时请求焦点，不使用固定动画延迟。所属窗口 resign key 清除 FocusState，以便返回后可重新请求。

首版仅两次 Task.yield 的方案实际失败，日志 `viewer-focus-debug.log` 编译通过不代表交互通过；已被最终窗口更新通知补偿替代。最终版本关闭后第一份即时 AX 曾仍显示 NSWindow，随后实际快捷键和后续 AX 验证宿主已接回输入；不宣称同步关闭函数返回前已完成焦点切换。

## 最终实际验收

隔离 UUID：AB0B0075-D3E1-445D-A0C6-98ECCA5848E4。生成 PNG、3 条照片、独立 defaults suite，不操作真实图库。

1. 在首张输入 `Final focus probe`，自动保存后撤销并关闭详情；不点击照片或编辑器，⌘⇧Z 生效，重开详情显示该文字。
2. 再次关闭详情，直接 ⌘Z；只读 SQLite 确认 3 条备注均为空。
3. ⌘E 打开真实导出目录 NSOpenPanel，左右方向键后 Escape 取消；Viewer 仍第 1/3 张。直接 ⌘⇧Z，再打开详情显示原备注，未额外点击编辑器；没有确认导出或写出文件。
4. 点击备注继续输入 ` kept`，左右键未导航，备注仍获得焦点。打开 Settings 后方向键未切后台照片；关闭 Settings 后，焦点仍在原备注编辑器，值为 `Final focus probe kept`。只读 SQLite 核对已保存。

以上证明本次操作序列，不代表所有窗口/辅助功能/动画时序都已覆盖。

## 构建、复核与证据

原始记录在项目外 `/private/tmp/ImageGallery-panel-review-20261021.778Hoo/`：

| 检查 | 终态 | 记录 |
|---|---|---|
| 最终 Debug | BUILD SUCCEEDED，exit 0 | viewer-focus-final-debug.log |
| 最终 Release 未签名 | BUILD SUCCEEDED，exit 0 | viewer-focus-final-release.log |
| 五项静态扫描 | 各 exit 0，整体 PASS，i18n 为 advisory | viewer-focus-static.log、viewer-focus-static/ |
| 发布配置检查 | 11 项 PASS，exit 0 | viewer-focus-release-gate.log |
| 关闭后撤销数据库快照 | 3 条空备注 | viewer-focus-closed-undo.txt |
| 设置返回持久值 | 首张带 kept，另两张为空 | viewer-focus-settings-return.txt |

仅有已知 AppIntents 元数据跳过提示；git diff --check 通过。独立只读复核指出文字开始未取消旧任务的问题，已补为开始/结束均换任务标识，复核确认无剩余必须修改项。复核不代替主代理的 GUI 证据。按照 AppKit 焦点边界规范，仅修复宿主生命周期，不绕过原生文本/菜单路由。

本轮首版 UUID B771011A-79D6-44E5-8117-1755648F40AA 和最终 UUID 均正常退出；应用自动清理测试图库。项目中仅保存结果记录，不新增永久测试源码/target。浏览器扩展仅随既有依赖编译，没有开展功能开发。

## 后续边界

- 前一份备注记录中“NSWindow 焦点下直接重做”待办，对上述详情关闭/导出取消序列已补齐；其他弹窗和主窗切换仍需各自验收。
- 紧凑窗口独立详情 NSPanel、导入面板、VoiceOver、三语言、签名沙箱及恢复界面仍未整体验收。
- 未测帧率、窗口更新通知运行开销或大型图库性能，不因编译/局部交互成功声称流畅度达标。第三批仍待第二批完成。
