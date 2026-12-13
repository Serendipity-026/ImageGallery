# 2026-12-12 工作区审查与验收记录

> 后续进展见 [Phase 15 验收记录](PHASE15-2026-12-12.md)。以下为修复前快照。

**结论**　当前工作树未通过完整验收。先核验恢复操作能否安全取消，以及启动回滚时图库与偏好能否保持一致。发布凭据和本地质量检查分别跟踪，参见[主计划 §1](../audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md)。

审查基线为 `949c8ee1` 加当时的 94 个已修改文件和 34 个未跟踪文件，包含播放实现、测试和媒体样本。仅检出该提交无法重现工作区。以下数量取自同步文档前的本地日志，未重新执行 12 月 8 日的 UI 矩阵。

## 实测结果

| 检查 | 结果 | 证据与解释 |
|---|---|---|
| Debug 编译和 XCTest | 编译成功，21 项通过 | macOS，方案 ImageGallery，仅运行 ImageGalleryTests |
| Swift Testing | 1,277 项中 1,275 通过、1 失败、1 跳过 | 151 个套件。音频和视频各产生一次断言失败，属于同一用例 |
| 扫描器自测 | 沙箱外复跑 119 项中 117 通过、2 失败 | 首次另有 Native Host 测试因 Swift 模块缓存不可写失败，复跑该项通过 |
| 初次静态检查 | 差异格式通过，文档状态失败 | `accept-20261212-175943`。设计总册缺少脚本匹配的 NP 任务说明，后续复验见下文 |
| 完整 UI、Release 构建和发布门禁 | 本轮未运行 | 既往定向测试结果仅适用于对应场景 |

- [网格辅助功能测试](../../ImageGalleryTests/UI/Grid/NativePhotoCellAccessibilityTests.swift#L40)仍预期外部应用提示。当前音视频进入查看器，网页链接才直接外开。复测时保留不朗读图片尺寸的断言。
- `managedPhotosDirectoryIsIncludedInBackups()` 因测试宿主无法稳定读取 Time Machine 排除属性而跳过，需用签名发行版人工核验。
- [网页批量导入文案](../../ImageGallery/App/ImageGalleryApp+Body.swift#L46)将数量转换为字符串传给 `%@`。检查器在 en、zh-Hans、zh-Hant 均无法识别该表达式，尚未观察到运行时格式错误。
- [播放画布](../../ImageGallery/Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift#L46)第 46、140 行直接指定字体，未通过 Typography 检查。该文件共 613 行，超出[架构规范](../../ARCHITECTURE.md#L46)的 400 行上限。

## 文档同步后复验

运行 `scripts/run-acceptance.sh --static-only`（`accept-20261212-180749`）。差异格式和静态分析均通过，包含 NP 状态及文档链接检查。扫描器自测仍有 2 项失败，分别为上述本地化表达式和播放画布字体。**静态矩阵整体未通过**。本次只改说明文档，未重跑应用单元测试。

## 代码审查发现

下表记录待复现风险。优先级表示建议的核验顺序。未在真实图库上注入故障，也未确认发生过数据丢失。

| 优先级 | 路径与触发条件 | 可能影响 |
|---|---|---|
| P1 | [删除恢复请求](../../ImageGallery/Services/Library/Restore/LibraryRestoreCoordinator.swift#L31)失败后，[设置协调器](../../ImageGallery/Scenes/Settings/LibraryMaintenanceCoordinator.swift#L172)清空进度和任务 | 取消入口消失。权限恢复后再次启动，仍可能消费用户试图取消的请求 |
| P1 | [启动流程](../../ImageGallery/App/ImageGalleryStartupCoordinator.swift#L36)在打开正式数据库和提交事务前已[写入偏好](../../ImageGallery/Services/Library/Restore/LibraryRestoreCoordinator.swift#L118) | 若随后启动失败，旧图库回滚时可能沿用备份的较短保留期，导致[启动清理](../../ImageGallery/Presentation/ViewModels/Content/ContentViewModel+Recycle.swift#L60)提前删除项目 |
| P2 | [网页和图片确认](../../ImageGallery/App/ImageGalleryApp+Body.swift#L68)各自排队，共用[导入会话](../../ImageGallery/Presentation/ViewModels/Import/ImportViewModel+Session.swift#L15)及无请求标识的结束通知 | 交错确认可能取消上一批下载，旧通知也可能提早放行下一批 |
| P2 | [进度条](../../ImageGallery/Features/PhotoViewer/Playback/MediaPlaybackCanvas.swift#L112)仅判断就绪和时长，定位回调忽略是否成功 | 时长已知但不可定位时，拖动后可能跳回 |
| P2 | [滑块焦点](../../ImageGallery/Features/PhotoViewer/Playback/PlaybackSlider.swift)（原审查位于 MediaPlaybackCanvas 第 492 行，后已拆分）在处理调整键后才显示自绘焦点环 | 仅用 Tab 进入时可能看不出焦点位置 |

复现方法与预期见[测试指南](../../TESTING.md#本轮回归场景)。键盘导航及历史定向 UI 证据见[播放方案](../design/VIEWER-MEDIA-PLAYBACK-PLAN-2026-12-11.md)。
