# 第二批：详情备注撤销同步与文件面板补验

日期：2026-10-21。状态：备注修复已实际回归；第二批仍进行中，扩展功能开发保持暂停。

## 真实缺陷与修复

R05/R11：备注自动保存后，保持编辑焦点按 ⌘Z，持久 note 已恢复空值，但输入框和截图仍显示撤销前文字。随后关闭详情，onDisappear 把旧 draft 再次保存，撤销被抵消。修复前在两个独立 UUID 图库中观察到显示不一致，并在第二轮用只读 SQLite 验证“保存文字→撤销为空→关闭又变回文字”。这不是只有 AX 缓存的推测。

位置：`ImageGallery/Features/PhotoViewer/Views/PhotoInfoInspectorView.swift:503`，PhotoNoteEditor 的 photo.note 变化处理。此前仅在失焦时同步 draft；现在先比较 draft 与旧 committed，无未提交输入时，即使聚焦也跟随已提交变更，再更新 committed。聚焦且有新草稿时保留本地输入。未增加全局按键监听或改变原生撤销路由。

按 AppKit 桥接规范检查焦点归属，实际修复保留在 SwiftUI 状态同步边界，没有扩大桥接层。按代码复核规范完成独立只读审查：onCommit→GridViewModel.updateNote→PhotoNotePersistence→saveWithLog 为同步链；备注 undo/redo 同步，650ms 防抖任务在 draft 更新后重建。复核未发现必须修改项。

## 修复后实际 GUI 与持久状态

使用新编译 Debug 应用、生成 PNG 和 3 条夹具记录。最终隔离 UUID：9F0998C0-BB3C-48C7-8035-6EAB1228143F，独立 defaults suite；没有操作真实图库。

- 输入 `Note undo regression`，方向键左右移动未改变 Viewer 第 1/3 张；只读数据库确认首张已自动保存、其余备注为空。
- 保持备注聚焦，⌘Z 后输入框恢复空；⌘⇧Z 后显示原文字；再次撤销后立即关闭详情，数据库仍为空，不再写回旧字。
- 重新打开详情显示空备注。后续重新聚焦并重做，文字与数据库均恢复，历史未丢失。
- ⌘E 实际打开导出目录 NSOpenPanel。方向键与 ⌘Z 后 Escape 取消，Viewer 仍第 1/3 张；未确认导出、未创建目录或输出文件。目录列表仅由系统面板显示，报告不保存无关私人文件名。
- 当前宽度实际呈现主窗口内悬浮详情卡片；没有据此宣称紧凑窗口独立 NSPanel 的输入路径也通过。

## 验证记录与限制

上轮 `/private/tmp/ImageGallery-review-20261020.gJ9Umh` 本轮已不存在；历史文档保留，但本轮不宣称重新读取了其中原始证据。新证据目录：`/private/tmp/ImageGallery-panel-review-20261021.778Hoo/`。

| 检查 | 结果 | 日志 |
|---|---|---|
| 修复前当前源码 Debug 重建 | BUILD SUCCEEDED，exit 0 | debug-build.log |
| 修复后 Debug | BUILD SUCCEEDED，exit 0 | note-sync-debug.log |
| 修复后 Release 未签名 | BUILD SUCCEEDED，exit 0 | note-sync-release.log |
| 五项静态扫描 | 全部 exit 0，整体 PASS；i18n 为 advisory | static.log、static/ |
| 发布配置检查 | 11 项 PASS，exit 0 | release-gate.log |
| 持久快照 | 保存、撤销后关闭、重做分别核对 | note-fixed-saved.txt、note-fixed-undo-close.txt、note-fixed-redo.txt |

仅见已有 AppIntents 元数据跳过构建提示。git diff --check 通过。实际 AX/截图证据在本轮工具记录，未虚构本地截图文件。没有新增项目内测试源码或 target。三个隔离运行均正常退出，应用清理了测试图库；逐个路径的不存在性联合检查收回 exit 0。

尚未完成：

1. 关闭详情/取消文件面板后，焦点落到 NSWindow 时，直接重做未生效；重新点入备注编辑器后重做成功。尚未证明问题由面板取消引入（打开面板前关闭详情也可能已使焦点落窗），继续定位该共同响应者边界，不提前认作面板独有缺陷或已修复。
2. 聚焦且存在未保存新输入时遇到持久变更的分支仅完成静态复核，尚未控制真实 GUI 的 650ms 竞争时序。
3. 紧凑窗口独立详情面板、真实导入文件面板、VoiceOver、三语言、签名沙箱、恢复界面和大图库性能仍未整体验收。本轮导入夹具使用测试入口，不能替代真实导入面板。
4. 构建为未签名本地产物；静态发布门禁不等于分发签名、公证或沙箱通过。没有测量动画帧率或滚动卡顿。

下一步先继续第二批焦点恢复与独立面板验收，不提前进入第三批。
