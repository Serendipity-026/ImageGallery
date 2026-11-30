# 第二批：实际窗口旋转、撤销与输入焦点验收

日期：2026-10-21。第二批继续进行，浏览器扩展功能开发保持暂停。

## 范围与修复

使用项目外 Debug 应用、生成的方向标记 PNG 和 3 条记录，每次使用独立 UUID 图库及 defaults suite，未操作真实图库。三个运行 UUID：C5BC3E2A-DF17-4509-B622-08ED4B1F0074、58F92944-7A8C-42C7-8ACA-5C7C8AF64687、5AFA0A88-76B8-4CF6-A19C-F39DFD447325，均正常退出并由应用清理隔离图库。项目内没有新增测试源码或 target。

1. **R05/R11：菜单切列表后撤销失效。** Viewer 旋转后返回网格，工具栏切列表，不点击行直接 ⌘Z 无效、编辑菜单撤销不可用、持久文件仍为旋转版本；点击表格后生效。`ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/ListTimeline/PhotoListView.swift:111` 改为挂载任务让出一次调度再请求焦点，执行时检查取消、主窗口身份、sheet/modal 和文字编辑者。
2. **R11：切网格抢搜索输入。** 搜索框有文字时由列表切网格，旧照片焦点请求抢走响应者，后续键入未进入搜索框。`ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotosCollectionGrid.swift:401` 在恢复前排除文字编辑、sheet/modal，通过检查后才消费请求 token。

没有替换原生文字撤销、添加全局按键监听或新 UndoManager。外部不可见 AppKit 探针表明，在 NSWindow 后追加 responder 不能兜底 Undo（窗口已消费动作），故未采用此方案。

## 实际观察

| 场景 | 结果与证据边界 |
|---|---|
| Viewer 旋转/撤销/重做 | 方向图上→右→上→右，胶片带同步。只读 SQLite 显示文件 URL/哈希随动作切换；撤销后的原文件字节哈希与夹具相等。 |
| 网格和列表缩略图 | 首张向右、另两张向上；重复组旋转后为 2、撤销后恢复 3。 |
| 最终补丁：工具栏切列表，不点行直接撤销/重做 | 重复组 2→3→2，快捷键生效。原字节验证与最终补丁界面复验分开记录，不声称每轮都复做文件检查。 |
| 最终补丁：搜索中列表→网格→列表 | 两次切换都保留搜索 focused；继续键入有效。`import-fixtureX` 无匹配，⌘Z 恢复空搜索和 3 张列表；原生撤销合并了连续输入，不是只撤销 X。 |
| 设置窗口输入边界 | 从图库及 Viewer 打开设置，按 →、⌘Z 再关闭；Viewer 仍第 1/3 张，数据库首张仍为编辑版本，其他两张为原图。搜索/设置快捷键没有误撤销照片。 |

原图 SHA-256：`2df3f33cd9f4338eff6f4f61928a5ad010ef8c2a4b77a0700e5c43c49da977f0`；右旋版本：`a740aacc63b9ab70b2b37f1900bd58ea6c3b75b8a0ca449a4f52267513bc5098`。

## 验证记录

证据位于项目外 `/private/tmp/ImageGallery-review-20261020.gJ9Umh/`：

- 最终 Debug：`gui-focus-boundaries-debug.log`，BUILD SUCCEEDED。
- 最终 Release 未签名构建：`gui-focus-final-release.log`，BUILD SUCCEEDED，exit 0。仅见已有 AppIntents 元数据跳过提示。
- 五项静态扫描全部 exit 0：`gui-focus-final-static.log`、`gui-focus-final-static/`。i18n 项属于 advisory。
- 11 项发布配置检查通过：`gui-focus-final-release-gate.log`；git diff --check 通过。
- SQLite 快照：`gui-pre-fix-database.txt`、`gui-focus-post-settings-database.txt`。AX/截图观察保留在本轮工具记录，未虚构本地截图文件。
- 独立只读复核未发现必须修改项，但指出 Task.yield 不是 AppKit 菜单关闭的正式屏障；仅确认上述实测路径通过，不宣称全部快速切换时序已证明。

## 未覆盖与下一步

Debug 为未正式签名本地产物；构建及配置门禁不等于签名沙箱、公证或发布产物验收。虽检测到开发签名身份，未修改签名配置或据此认定分发条件满足。

详情按钮已显示开启，但主窗 AX/截图未覆盖独立详情面板内容，故其输入验收不记通过，也不能据此判定面板不存在。文件面板、关联信息面板、快速切换后立即打开 sheet/设置的竞争时序、VoiceOver、三语言仍待补。原生菜单 AX 子项偶发失效属于工具异常，未直接认作产品缺陷。

主窗口是 singleton，没有执行实际两个主窗口的图形测试。未测动画帧率、滚动卡顿、CPU/内存和大图库，不能推断流畅度达标。

下一步继续第二批面板/输入及签名沙箱验收，再进入第三批性能和发布绑定。先前额度限制后的补充回归已见镜像/草稿结果的补验章节，不再将历史中断列为当前阻断。
