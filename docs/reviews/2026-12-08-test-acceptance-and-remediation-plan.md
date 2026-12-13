# 2026-12-08 测试验收结果与下一阶段修复计划

> 后续复验见 [Phase 16 记录](PHASE16-2026-12-12.md)。下文保留当日基线。

状态：当时待执行的修复计划；不替代 `docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md` 中的项目任务状态。基线：本地提交 `949c8ee1`，分支 `codex/worktree-consolidated-2026-07-20`；验收 ID `accept-20261208-231541`。测试期间工作区无未提交改动。当前分支比本地记录的 origin 跟踪分支领先三个提交，推送结果应另行核实。

## 1. 验收结论与证据边界

**当前版本未通过完整验收。** 静态门禁及构建通过；完整单元测试停滞并被中断；UI 测试完成但有 27 项失败。失败是排查线索，尚未逐项判定为产品缺陷、测试合同过时或环境问题。

| 阶段 | 结果 | 说明 |
| --- | --- | --- |
| git diff --check | 通过 | 工作区差异检查 |
| 静态分析 | 通过 | 包含建议项，非零建议不等于门禁失败 |
| 扫描器自测 | 通过 | 使用临时编译器缓存 |
| build-for-testing | 通过 | 全新 DerivedData |
| 完整单元/集成 | 未完成 | `ChromiumHostInstallerTests.extensionIdentifier_withAKeyIgnoresTheFolder` 停滞；约 124 秒后终止 xcodebuild，结果包不可读取。不是断言失败或通过的证明 |
| UI | 失败 | 68 项：41 通过、27 失败、0 跳过 |
| Release 构建 | 通过 | 不代表签名、公证和隔离安装通过 |
| 发布配置门禁 | 通过 | 11 项通过，不等于完成正式发布 |

**补充重跑：** 排除整个 `ChromiumHostInstallerTests` 套件后，Swift Testing 报告 1,152 项、136 个套件、8 条断言问题；另有 `BrowserExtensionInstallFlowTests.loadStep_namesTheFolderThePickerNeeds` 宿主异常退出，Xcode 列为失败。该补充运行不是完整单元基线。UI 运行开始时与这次单元重跑短暂并行，前台状态和可点击性失败可能受到干扰，必须串行独立复现；不能据此解释全部失败。

证据（临时目录，可能被系统清理，执行修复前应复制或重新生成）：

- `/tmp/imagegallery-complete-20261208-report.md`：验收总表。
- `/tmp/imagegallery-complete-20261208/单元_集成测试:_ImageGalleryTests.log`：完整单元停滞日志；原 `Unit.xcresult` 不完整。
- `/tmp/imagegallery-complete-unit-excluding-chromium.log` 与 `/tmp/imagegallery-complete-unit-excluding-chromium.xcresult`：排除套件后的结果。
- `/tmp/imagegallery-complete-20261208/UI_测试:_ImageGalleryUITests.log` 与 `/tmp/imagegallery-complete-20261208/UI.xcresult`：68 项 UI 结果及附件。
- `/tmp/imagegallery-complete-20261208/`：其余原始阶段日志和派生数据。

## 2. 修复原则与边界

1. 先在隔离图库、单一测试进程和可交互图形会话中复现，记录提交、系统版本、窗口位置和结果包；不要并行运行会启动同一应用的 UI 与单元宿主。
2. 按证据分类：产品缺陷修产品；合同改变且符合当前设计时更新测试并说明依据；环境问题修测试环境或隔离机制。不得为了通过而直接删除断言、跳过失败或恢复已废弃设计。
3. 涉及删除、备份、恢复和导入的测试只用临时图库及可丢弃样本；不删除真实图库、旧 store、缓存或未提交工作。
4. 保持用户已决定暂停的 NP-1204/1205/1207/1208/1209；不自动恢复已取消的 NP-1408。NP-805 正式签名和公证仍按主计划处理，未取得凭据不标记完成。
5. 每组修复后运行相关定向测试；完成全部组后重新运行完整矩阵，不用局部通过代替全量结论。

## 3. 分阶段执行

### P0：恢复可信测试基线

- [ ] **T0-1 单元停滞**：单独运行 `ChromiumHostInstallerTests` 的卡住用例，采集测试宿主进程栈、临时目录及文件复制状态，确认是路径解析、权限、文件协调、死锁还是测试运行器问题。随后单独复跑同套件全部用例。验收：有可复现的原因和修复或清晰的环境阻塞；目标用例和套件有完整可读结果包。
- [ ] **T0-2 异常退出**：单独运行 `BrowserExtensionInstallFlowTests.loadStep_namesTheFolderThePickerNeeds`，检查 crash report / xcresult 与复现次数，隔离并行应用进程的影响。验收：确定异常原因并修复；用例连续两次通过或记录可重现的外部阻塞。
- [ ] **T0-3 UI 环境**：串行运行 UI，确保仅有目标隔离进程；核对主窗口位于可见屏幕、缩放及焦点。优先独立复跑 `BatchInfoInspectorUITest`、`FolderTest` 和一个 `Not hittable` 用例，保存截图和 AX 层级。验收：将前台/不可点击失败判定为环境、测试或产品原因，并记录证据。不要直接将所有 27 项归因于环境。

### P1：单元测试合同与数据可靠性

- [ ] **T1-1 缩略图设置和迁移**：排查 `ContentViewModelInitTests.init_withProvidedSettings_storesSameInstance` 期望 142 与当前设置的差异，以及 `SettingsMigrationPolicyTests.historicalSizesMigrateToTheNearestSupportedTier` 对 200→207 的期望。对照当前尺寸策略和历史持久化兼容性，保留正确的迁移行为。验收：旧值迁移、边界值与新设置保存/重启通过；不能仅改测试数值掩盖迁移回归。
- [ ] **T1-2 文案与视觉合同**：核对 `ContentViewModelStateTests.currentViewSubtitle_empty_returnsZeroPhotos` 的“0 张”与当前多素材文案；核对 `InkPaletteTests` 的浅色 secondary RGB 和 `PhotoNavigationOverlayTests` 的静止透明度与现行设计。用已批准设计与当前渲染确定期望，再修实现或更新测试。验收：对应定向测试通过，浅深色和悬停/非悬停证据可检查。
- [ ] **T1-3 取消恢复的安全边界**：`LibraryRestoreCoordinator.cancelScheduledRestore` 忽略删除失败，但调用方仍显示取消成功。让失败可报告，确保不能把残留恢复请求误当成已取消；测试取消时删除失败、成功、重启后行为及重复操作。验收：失败清楚提示，成功取消后无待恢复请求；隔离图库保持可用。

### P1：按用户任务修复 UI 失败

逐组串行运行失败用例，先重现并比对当前交互合同；每组记录失败原因、修改和结果包。

- [ ] **U1 选择与整理**：批量信息 2 项、色标/评分 2 项、多项目归属、标签概览；检查选择集、工具栏启用状态、菜单与批量动作。
- [ ] **U2 导航与布局**：项目侧边栏 3 项、查看器/工具栏 4 项、侧边栏缩放 1 项；核对可点击区域、侧栏继承、返回定位和当前列数策略。既有设计要求保持列数稳定，不以旧断言强行要求缩略图随侧栏变化放大。
- [ ] **U3 导入、搜索与上下文菜单**：导入消息及菜单 3 项、搜索与键盘编辑 3 项；验证筛选和搜索的状态、焦点及可恢复性。
- [ ] **U4 删除与恢复**：最近删除 2 项和撤销 1 项；以可丢弃图库验证误删、恢复、永久删除和 Undo 的数据结果，而不仅验证按钮存在。
- [ ] **U5 设置与本地化基线**：设置架构、外观、三语言启动和视觉截图共 4 项；先核对当前文案、控件语义及窗口位置，再调整实现或过时快照。此项仅覆盖现有失败回归，不重新领取已取消的 NP-1408。

验收：27 个原失败用例均有逐项处置结果；产品缺陷有回归测试，测试过时有明确设计依据，环境阻塞有复现证据。所有可运行项目串行通过，不能笼统关闭。

### P2：完成受影响界面的打磨验证

- [ ] 设置分段控件：最小和默认窗口、三语言、较大文字；检查自动纵向排列、截断、焦点顺序与控件可操作性。
- [ ] 筛选与空状态：300/320/440 pt、长标签、多条件、失效标签和短窗口；检查条件可见、单项清除、搜索与筛选独立清除。
- [ ] 查看器：图片、PDF、Markdown、Office 的详情面板开合、快速反向及缩放；确认页码、阅读位置和画面无明显跳动，并检查减少动态效果。
- [ ] 工具栏与长名称：检查图标提示、键盘焦点和完整名称获取方式；不要将悬停提示视为键盘或 VoiceOver 可访问性的替代。

验收：保存代表性浅深色截图与必要录屏，记录系统设置、语言、窗口尺寸和样本；尚未观察的组合明确标为未覆盖，不用静态源码代替视觉结论。

### P3：最终回归与交付

- [ ] 在单一可交互图形会话、隔离图库中，针对最终提交串行运行完整 `scripts/run-acceptance.sh --keep`；按环境需要启用 `--disable-swift-sandbox` 和伪终端。每阶段保存退出码、日志和可读取的 xcresult。
- [ ] 单元与 UI 全部通过，静态分析、扫描器、Release 构建和发布门禁通过；若未通过则记录准确失败和归因，不宣称验收通过。
- [ ] 检查 README 的仓库、下载地址和多素材描述是否与实际分发一致；正式签名、公证与 Gatekeeper 验证仍依赖 NP-805 的条件。
- [ ] 将确认的任务状态同步至主计划；本文件保留为本轮证据与执行清单。

## 4. 建议的执行顺序

T0-1 → T0-2 → T0-3 → T1-3 → T1-1/T1-2 → U1–U5（按依赖串行）→ P2 → P3。若复现揭示删除/恢复或原文件安全问题，立即提高其优先级。每一步以实际结果为准，不预设全部 UI 失败的同一根因。

## 5. 修复进展（2026-12-08）

- T0-1：安装器套件单独重跑 25 项通过；完整单元测试再次在文件复制阶段耗时较长，进程采样显示等待 `FileManager.copyItem` 内的 `open`，随后自行完成。原因尚未确定，不再断言永久死锁；需观察后续运行时长。
- T0-2：完整单元测试串行重跑时，安装流程宿主异常未再次出现；不能据一次通过判定根因。
- T1-3：取消已安排恢复时，删除请求失败不再报告取消成功，转而提示恢复仍可能执行；增加删除失败、成功及重复取消测试。备份恢复套件 11 项通过。
- T1-1/T1-2：依照现行连续缩略图尺寸策略、素材文案，以及 2026-12-02 对比度与导航箭头改进，同步过时测试合同。完整串行单元测试 1,264 项通过（`/tmp/ig-unit-fixes-20261208.log`）；该结果不包括 UI。
- U1/U2：正常 Debug 签名、无并行单元宿主的 5 项复跑起初 4 项失败；修正当前“项目”和“项素材”的旧文案断言后，批量信息 2 项及项目侧栏 2 项通过；`FolderTest.test_projectOverviewUsesSidebarSearchAndSharedToolbar` 仍因 `sidebar-allAlbums` 不可点击失败。结果：`/tmp/ig-ui-repro-updated.log`；`/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.08_23-49-14-+0800.xcresult`。
- 三语言目录检查及 `git diff --check` 通过。其余原 UI 失败、P2 视觉验收和最终完整矩阵仍未完成。
- U3：单独串行复跑搜索 4 项，1 项通过、3 项失败（搜索建议进入查看器、Command-F/Escape、文本编辑）。日志 `/tmp/ig-ui-search.log`，结果包 `/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.08_23-50-38-+0800.xcresult`。失败可独立复现，具体原因与修复仍待确认。
- U3 后续：按当前第二次 Escape 关闭搜索面板的行为更新旧测试，`SearchTest` 3 项复跑中 2 项通过、文本编辑命令 1 项仍失败；搜索建议用例仍待排查。日志 `/tmp/ig-ui-search-updated.log`。整体 UI 测试未重跑，不能宣称 UI 已通过。
- U2 后续：项目概览失败时按钮位于侧边栏滚动区外；测试滚动后再检查可点击性，`FolderTest` 3 项通过。日志 `/tmp/ig-ui-folder-scroll2.log`，结果包 `/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.08_23-59-11-+0800.xcresult`。
- U3 进一步诊断：搜索建议测试等待隔离样本出现后仍失败；输入完成时搜索框和值正确，等待建议时面板消失。此前“仅为导入时序”的假设不成立，根因待查；日志 `/tmp/ig-ui-search-diagnostic2.log`。`SearchTest` 中搜索文本编辑命令用例仍失败。整体 UI 矩阵尚未重跑。

### 2026-12-09 搜索交互修复

- 系统日志显示搜索输入停顿触发了 `NSSearchField` 的延迟 action，调用 `submitSearch → applySearch` 并关闭面板；清空文本也会产生 action。改为由编辑器回车命令明确提交，文字变化继续由 delegate 更新建议。诊断日志已从产品代码移除。
- 搜索与建议 UI 回归 4 项全部通过（输入、建议、方向键/回车、Escape、复制粘贴及撤销）：`/tmp/ig-search-return-fix.log`；结果包 `/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.09_00-04-14-+0800.xcresult`。
- 搜索协调器单元回归 3 项通过，包含回车仅提交一次。剩余原 UI 失败尚未全部复跑；本条不代表最终完整矩阵已通过。

### 2026-12-09 查看器与工具栏修复

- U2：辅助功能树中同一工具栏组的导入、导出、删除、消息按钮均被错误读为“导入”。为共享按钮组增加包含子元素的语义容器；20 次图库/查看器往返中四个按钮各自的名称保持正确。
- 查看器侧边栏在窄窗口按既有策略收起。两个测试现先在宽窗口的图库中确认侧栏可见，再进入查看器验证继承和切换；列表测试采用当前“素材列表”标签。原 4 项失败均通过：`/tmp/ig-viewer-fix-final.log`，结果包 `/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.09_00-11-58-+0800.xcresult`。
- 共享容器变更后，搜索、搜索建议及批量信息共 6 项 UI 测试通过：`/tmp/ig-toolbar-crosscheck.log`。其余原 UI 失败尚未全部复跑，最终完整矩阵仍未完成。

### 2026-12-09 导入与恢复进展

- U3/U4：按当前“素材列表”和“加入项目”文案、AppKit `OutlineRow` 角色更新回归测试；最近删除返回图库前先滚动侧栏。消息弹出层从单个工具栏按钮改为挂载在工具栏组，普通图库中消息面板、删除后撤销及导入右键菜单定向测试通过。
- 串行复跑导入、最近删除、撤销共 10 项：9 项通过；`RecycleBinTest.test_recycleBinRestore_viaSidebar` 仍失败，恢复成功后最近删除模式中的消息/撤销内容未能在辅助功能树中找到。日志 `/tmp/ig-import-trash-final.log`。在恢复之前打开同一模式的消息面板也未能通过，说明问题不限于恢复操作；诊断显示点击与弹出内容 onAppear 均发生，但尚不能确认具体原因。
- 删除与恢复数据层定向回归 22 项通过：`/tmp/ig-trash-unit-20261209.log`。本结果不代表消息弹出层或完整 UI 已通过。
- 2026-12-09 09:27 与 09:29 的 UI 复跑均在开始用例前报 `Timed out while enabling automation mode`；图形会话检查也超时。临时诊断日志已从源码移除。需在图形自动化恢复后继续复现，避免根据未执行测试推断结果。

### 2026-12-09 最近删除消息面板修复

- U4：独立工具栏模式中，消息弹出层虽创建但内容不在测试可访问的界面树中；将这类模式的弹出层锚定到稳定的窗口内容区域，普通图库保留原工具栏锚点。恢复后的撤销入口、普通图库消息和删除后撤销定向 UI 共 3 项通过：`/tmp/ig-message-dual-anchor.log`。
- 依当前空状态文案更新断言，并加强侧边栏滚动等待；最近删除 3 项 UI 全部通过，包括恢复、撤销恢复、永久删除与清空确认：`/tmp/ig-trash-stable-final.log`；结果包 `/tmp/imagegallery-complete-20261208/DerivedData/Logs/Test/Test-ImageGallery-2026.12.09_09-40-10-+0800.xcresult`。
- 删除与恢复数据层 22 项通过：`/tmp/ig-trash-unit-20261209.log`。普通图库导入与菜单 6 项在本轮此前复跑中通过。其余 UI 失败及最终完整矩阵仍待处理。

### 2026-12-09 消息面板打磨

- 各工具栏模式统一使用窗口内稳定锚点，并由按钮位置更新横向坐标；图库、最近删除、查看器和项目概览的自动化检查确认面板在按钮附近，查看器窗口缩放后仍跟随。项目概览和查看器均检查了 Escape 关闭。
- 消息面板区分当前状态与导入历史；清除历史仅影响导入记录，空状态明确为“暂无历史消息”，增加关闭按钮、辅助状态说明和三语言文案。内容区域统一滚动并限制高度。
- 带撤销、后续动作或错误的反馈不再按普通提示计时过期；新的反馈仍可能替换当前条目。UI 验证等待超过 5 秒后可撤销，清除导入历史不移除撤销入口。
- 消息/恢复/撤销定向 UI 4 项通过：`/tmp/ig-message-complete-final.log`；项目概览定位与 Escape 通过：`/tmp/ig-message-project-final.log`；消息关闭按钮通过：`/tmp/ig-message-close-ui.log`。反馈与恢复单元测试 16 项通过：`/tmp/ig-message-unit-20261209.log`；静态门禁通过。
- 图形会话工具连接超时，本轮未完成人工浅深色截图检查；定位结论来自辅助功能元素坐标，不代表像素级视觉验收。最终完整 UI 矩阵仍待执行。
