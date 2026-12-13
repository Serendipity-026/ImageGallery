---
id: REVIEW-GOVERNANCE
title: Phase 18.5 工程结构与文件治理
type: review
status: accepted
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: Phase 18.5
---

# Phase 18.5 工程结构与文件治理

[主计划](../plans/master-plan.md) · [目录地图](../architecture/directory-structure.md) · [工具入口](../../scripts/README.md) · [历史资料](../archive/README.md) · [路径对照](../evidence/governance-20261213/swift-paths.tsv)

## 第一批 FS-001–004 · 恢复点

开始时原 HEAD 为 a6adba36b271bc477d8859b8957a1d4787f08e35。1,243 个受控路径中 123 个已修改，另有 172 个新增文件，含 29 个 Swift 文件、13 个媒体夹具、9 份设计与评审文档及 121 个证据文件。原暂存区为空。

在 Git 根的上一级私有目录 .governance-backup-20261213 保存 baseline.bundle 与 manifest.json，未在原分支上创建提交。独立快照 bd1b24d617abdb4d2464b0498bd3509cc6df0e69 只含当时的工作文件，原历史留在原仓库。bundle 的 SHA-256 为 91cc95834c7883df39763581bd05c40d5145e0c21e52f11afee00dd6aaf8d97b。用 git bundle verify 后克隆到新目录，逐项核对 1,415 个文件的哈希、类型和执行位，包含提交钩子的相对符号链接。独立检出运行 ImageGalleryTests，通过构建与测试，14 个 UI 夹具与产物内容一致。

恢复时在备份目录运行 `git clone baseline.bundle ../ImageGallery-recovered`，向不存在的目录检出，再比对清单。不要直接覆盖工作树。该快照不含用户图库、私有工作记忆、证书或完整 Git 历史；本机备份不随代码发布。

## 第二批 FS-005–008 · 根目录与输出

保留内部 Git 根，避免改变 Xcode 和本地工具的基础路径。外层旧资料原件在私有备份的 retired，原始副本在 outer。四份文档归档，迁移文档替换个人主目录，四张独有设置截图归入原场景，两个扩展截图经逐字节比对沿用仓库版。保留外层工作记忆与本地配置。

四个旧构建目录先备份 Logs、TestResults 与 info.plist 并逐字节校验，再清理 23 个可再生编译、模块、SDK 与索引缓存目录。build 从 2.4 GB 降至 342 MB，五份 xcresult 及产品、覆盖率、NativeHost、store 均保留。

## 第三、四批 FS-009–016 · 文档与工具

14 份六月历史记录移入 archive，主计划与总册保持原路径。旧交接全文另存，仅修正相对链接。文档检查覆盖 Git 已跟踪和未被忽略的新 Markdown、图片、HTML 锚点、行区间与中文路径。修复已拆出的播放滑块失效链接。文档涉及个人路径的检查同步覆盖新增文件。保留本地启动、CI、性能工具、扩展镜像与钩子入口，通过职责索引统一查找。

## 第五、六批 FS-017–024 · 源码与测试

先比对 241 个 Swift 文件的迁移前后内容，再拆分两个视图。主内容视图从 758 行降至 329 行，搜索与工作区面板移入同类型扩展。筛选面板字段独立，状态仍由原视图管理。未改变 Xcode 目标、数据库 schema、偏好键、测试标识和夹具位置。34 个 UI 测试源文件按场景分组。旧审查中的文字路径代表当时结构，现行链接随迁移更新。

生产源码直接包含超过 15 个 Swift 文件的目录从 11 个降到 0 个。超过 400 行文件从 13 个降至 11 个，超过 600 行从 2 个降至 0 个。AppRuntimeEnvironment 与 LibraryBackupService 保持完整，后续在独立的启动或备份任务中评估。规模提示不触发机械拆分。

## 第七批 FS-025–028 · 验证

目录规范和检查详见[目录地图](../architecture/directory-structure.md)。本轮验收分开执行静态门禁与完整 Xcode 矩阵。签名版 Time Machine 排除属性保留人工验证，正式公证不在本轮范围内。

- fs-static 通过差异格式、静态分析与 121 项工程工具自测。四个 scripts/tests/*.mjs 独立通过。Safari 弹窗测试改为读取实际 HTML 元素并验证保存网页、图像选择和部分交付，扩展生产代码不变。
- fs-final 已完成 build-for-testing，单元与集成测试 1,313 通过，0 失败，1 跳过。迁移后 14 份 UI 测试夹具再次逐字节通过。UI 共 166 项全部通过，0 跳过，用时 42 分 49 秒。Release 构建及 11 项本地发布门禁均通过。

### 复验与交付

在 Git 根运行以下命令。完整 UI 验收需要可交互的 macOS 桌面。用新的运行编号避免覆盖先前结果。

~~~sh
scripts/run-acceptance.sh --static-only
for test_file in scripts/tests/*.mjs; do node "$test_file" || exit 1; done
scripts/run-acceptance.sh --skip-static --keep
~~~

本机结果目录由私有备份的 session.txt 指向，static.log、final.log 与 final 下的 Unit.xcresult、UI.xcresult 用于复核。系统临时目录可能被回收。私有备份另存摘要。版本控制只保留[路径对照](../evidence/governance-20261213/swift-paths.tsv)和本报告，不提交日志、工作快照与用户配置。

比对治理前后独立快照，239 个迁移的 Swift 文件内容未变，另 2 个视图拆出 3 个同类型扩展。全部原始文件均有对应落点。原工作区的 HEAD、索引与历史保持不变。Git 在未暂存时将文件迁移显示为旧路径删除、新路径未跟踪。可在新目录克隆私有 organized.bundle 后用 `git diff --find-renames HEAD^ HEAD` 查看纯治理差异，不能将该独立历史直接合并回主仓库。

### 后续观察

治理前的 UI 日志和本轮测试均有工具栏 minSize / maxSize 弃用、视图更新期间修改状态的警告。本轮另记录线程优先级等待和 Swift 主执行器隔离编译警告。后续按模块定位，未在本次迁移中修改运行机制。NP-1906 从 01 主图库样稿继续。
