# 第二批跟进：旋转入口接入精确版本事务

日期：2026-10-21。状态：生产入口已切换，隔离入口/事务联测及构建通过；实际界面、签名沙箱验收未完成。第二批保持进行中，浏览器扩展功能开发继续暂停。

## 实现与证据位置

- `GridViewModel+Operations.swift` 移除直接调用 `PhotoRotationService.applyOrientations` 的入口，以及启动 Task 后立即视作成功的旧撤销包装。
- 新 `GridViewModel+Rotation.swift` 统一原有工具栏、菜单、快捷键调用的 `rotateSelected`；冻结有序照片 ID，进度、完成、部分失败及版本切换失败均走原有反馈通道。成功单张与部分成功也提供绑定该历史条目的撤销动作；失败项不进入历史。
- 新 `Services/PhotoRotationCoordinator.swift` 由窗口拥有，连续请求异步排队。执行每一项前在新上下文读取当前版本 URL，不重用上一请求开始前的 URL，也不在 await 后读取原选择对象。取消排队请求不打断前一个请求；已提交的变更仍登记历史，不能因后续取消丢失恢复能力。
- 旋转与撤销/重做使用已有 `PhotoRotationTransaction` 和 `OriginalEditRetention`，保留精确字节版本、更新 URL/哈希/大小/尺寸并同步发布。只登记成功 Change，逆操作整批原子切换；异步 Result 返回 true 后才移动栈，失败保留原条目。各旋转请求不做旧式时间窗合并，避免部分复合逆操作失败后无法安全重试。
- 操作与逆操作持有临时照片保护 token，防止文件工作期间永久删除相关照片；结束只释放自身 token。版本提交进一步拒绝已进入回收站的照片，恢复后允许重试。
- `GridViewModel+Dependencies.swift`、`ContentViewModel+GridCollaboration.swift` 传递所属窗口已有的 PhotoStorage，避免绕过隔离/自定义根目录使用默认图库。未连接场景默认 nil，不初始化默认存储；入口同时要求 context/storage 就绪。
- `PhotoListView.swift` 的列表缩略图原先只按照片 ID 加载；改为 ID + 文件 URL，并在展示和异步回调中校验来源，避免切换旋转版本后仍显示旧图。SwiftUI 网格 `PhotosThumbnailCell.swift` 同样把 URL 加入加载标识。原生网格已有文件来源请求身份；Viewer 已有带来源的加载键，本轮未改其动画。
- 新增部分完成、历史版本失败两条简体、繁体及英文文案。失败反馈不承诺已经缺失的原文件一定存在。

## 实际验证

项目外证据目录：`/private/tmp/ImageGallery-review-20261020.gJ9Umh/`。临时探针使用真实生产模型、文件存储、版本事务、协调器、撤销管理器，以及实际 `GridViewModel+Rotation.swift` 方法；场景状态、文案/反馈 sink、图像缓存等外围为替身，不冒充完整 GridViewModel 或 SwiftUI/AppKit 窗口验收。

| 检查 | 结果 | 日志 |
|---|---|---|
| 协调器初轮 | 107 PASS，exit 0 | rotation-coordinator-first.log |
| 真实入口方法接入 | 116 PASS，exit 0 | rotation-entry-integration.log |
| 依赖收口后的旋转/入口/历史/恢复检查 | 119 PASS，exit 0 | rotation-entry-final-results.log |
| 新增受控 forward/undo 交错后的完整探针 | 143 PASS，exit 0 | rotation-entry-interleaving.log |
| 永久删除及并发回归 | 395 PASS、0 FAIL，exit 0 | purge-after-rotation-entry.log |
| 异步撤销栈回归 | 44 PASS，exit 0 | undo-after-rotation-entry.log |
| 最终 Debug 未签名构建 | BUILD SUCCEEDED，exit 0 | rotation-entry-injected-storage-debug.log |
| 最终 Release 未签名构建 | BUILD SUCCEEDED，exit 0 | rotation-entry-injected-storage-release.log |
| 最终静态检查 | 五项 exit 0，整体 gate PASS | rotation-entry-final-static.log |
| 发布配置检查 | 11 项 PASS，exit 0 | rotation-entry-release-gate.log |

最终联测覆盖原有版本/中断恢复场景，以及新增：

- 全部失败不注册历史、不刷新缩略图；混合批次去重 ID，只登记成功项，保留多帧原文件。
- 双上下文发布保留未保存备注，不提前保存该备注；稍后保存不回写旧文件 URL。
- 快速连续正反旋转按最新已提交版本串行执行；取消中间请求后，后续请求仍可完成；逐步撤销/重做恢复完整版本链。
- 版本文件被外部改变时，撤销反馈失败且保留条目；恢复文件后重试成功；精确恢复原始缺失方向字段的文件字节。
- 已在回收站的照片拒绝切换版本并保留重试历史；恢复照片后可重试。
- 真正入口方法的空选反馈、部分成功计数、运行中改选择不改变目标、按成功 ID 刷新、toast 驱动真实 async undo 及历史 redo。
- 6 轮在正向请求的照片保护 token 已登记、完成回调尚未发生时触发上一条旋转的 undo，确认确实处于 await 文件准备期间；均观察到 inverse 先提交、新 forward 因旧版本失效被拒绝，历史保留 redo，原字节完整。探针也校验另一提交顺序的合法状态，但本次没有实际捕获 forward 先提交分支，不能把它记为已验证。临时交错探针初次编译因 throwing 布尔表达式语法退出，修正临时探针后重新编译执行 exit 0；不是产品构建失败。

独立只读代码复核未发现有充分证据的 Critical/Important/Minor 问题，复核范围包括任务生命周期、FIFO/undo 交错、结果推进、版本保留、发布和来源刷新；随后另行确认可选 storage 的生产接线完整。该复核不替代运行结果。最终构建仅有已知 AppIntents 元数据跳过提示；`git diff --check` 通过。

## 验收边界与下一步

未启动真实用户图库，未恢复任何项目内测试源码或测试 target。浏览器扩展没有功能修改，现有 scheme 的依赖编译不视作恢复扩展开发。

本轮未测量滚动/动画帧率、长批次主线程耗时或内存；不能由后台 Task 或绿色构建推断实际流畅。仍需实际网格、列表、Viewer、多窗口、菜单/快捷键、焦点、辅助功能与签名沙箱验证。窗口间同时改同一文件仍由版本冲突检查拒绝不安全提交，本轮队列只承诺同一窗口连续旋转的顺序，不声称所有编辑全局串行。

下一步补 R12 受控异步会话时序及第二批实际交互验收，再进入第三批性能和发布绑定工作。R05/R06 的入口激活已完成，不再把“入口未切换”作为当前状态；完整第二批尚未达到关闭条件。
