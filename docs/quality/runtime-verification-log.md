---
id: STANDARD-RUNTIME-VERIFICATION-LOG
title: 运行时验证记录
type: standard
status: active
version: 1.0
created: 2027-01-02
updated: 2027-01-02
scope: ImageGalleryTests / ImageGalleryUITests
---

# 运行时验证记录

记录候选提交在 CI 与发布前实际执行运行时测试的结果：`test` workflow 的 `Build and Test` job（`ImageGalleryTests` 按 `ImageGallery.xctestplan` 的 `Simplified Chinese` 与 `English` 两个配置各运行一次）、`workflow_dispatch`（`ui_tests=true`）触发的 `UI Test (manual)` job，以及可交互图形会话中的 `scripts/run-ui-smoke.sh`。静态门禁全绿不能替代本表；PR 与发布记录须附 run URL 与 `xcresult-<run_id>` artifact。失败项保留失败阶段与后续修复提交。

| 日期 | 提交 | 验证类型 | 环境 | 结果 | 证据 |
|---|---|---|---|---|---|
| 2027-01-02 | `9f3f5b26` | CI `Build and Test` | `macos-26-intel` / Xcode 26.6 | 失败（Build） | run 53243243728：`PhotoThumbnailBadgeSurface` 的成员构造器在 Xcode 26.6 下为 `private`；修复 `a5b8ddda` |
| 2027-01-02 | `b1cfbee6` | CI `Build and Test` | 同上 | 失败（Build） | run 53244816249：`DialogFooter`、`FeedbackSurface` 同为私有存储属性派生私有构造器；修复 `5c12f9dd` |
| 2027-01-02 | `5c12f9dd` | CI `Static Analysis` + `Build and Test` | 同上 + `ubuntu-latest` | 失败（静态门禁 + 测试编译） | run 53245566824：`GalleryStateMatrix.column` 因格式化变成复杂度候选；`Phase6PresentationPolicyTests` 的全局可变标志在严格并发下报错；修复 `2a469299` |
| 2027-01-02 | `2a469299` | CI `Static Analysis` + `Build and Test` | 同上 | 失败（测试编译） | run 53246891883：`DocumentPageThumbnailComposerTests` 的 `#require` 宏与 `color(of:)` 冲突；修复 `cc475af9` |
| 2027-01-02 | `cc475af9` | CI `Build and Test` | 同上 | 失败（运行时断言，1454 测试 7 项失败） | run 53248141563：已移除偏好初始化时被写回（8 个键）、英文配置下断言写死中文或假设、PDF 离屏缩放视口；修复 `5c20ba1b`、`8afedb43`、`c29f919e` |
| 2027-01-02 | `5c20ba1b` / `8afedb43` | CI `Build and Test` | 同上 | 失败（仅 PDF 缩放视口测试） | run 53249947164、53251303858：仅 `snapshotGeometryChangesWhenThePDFZoomChanges` 失败 |
| 2027-01-02 | `c29f919e` | CI `Static Analysis` + `Build and Test`（增量格式检查 + build + zh-Hans/en 两配置 `ImageGalleryTests` + 覆盖率） | `macos-26-intel` / Xcode 26.6 | **通过** | [run 53253096492](https://github.com/Serendipity-026/ImageGallery/actions/runs/53253096492)：`Build and Test` success（`Lint changed Swift files`、`Build`、`Unit Tests (full ImageGalleryTests target)`、`Coverage report` 均 success）与 `Static Analysis` success；产物 `xcresult-53253096492`、`coverage-53253096492`、`static-analysis-53253096492` |
| 2027-01-02 | `035c280a` | CI `Static Analysis` + `Build and Test` | 同上 | **通过** | [run 53254592549](https://github.com/Serendipity-026/ImageGallery/actions/runs/53254592549)：全部 job success；该 run 的增量格式门禁因浅克隆 `no merge base` 静默空跑（`No Swift files to lint.`），真实执行路径由 `cbce797f` 修复 |
| 2027-01-02 | `035c280a` | CI 手动 `workflow_dispatch`（`ui_tests=true`）完整 `ImageGalleryUITests` | `macos-26-intel` / Xcode 26.6 | 失败（`UI Test (manual)` 120 分钟超时；同 run 的 `Build and Test` 被门禁缺陷阻塞、`Static Analysis` 被 3 分钟超时取消） | [run 53256993902](https://github.com/Serendipity-026/ImageGallery/actions/runs/53256993902)：`UI Test (manual)` 运行 2h00m 后于 07:57:15Z 被 `timeout-minutes: 120` 取消，停在 `FilterPanelUITest.test_mediaKindsFitOneRowAndSupportMultipleChoices`；已完成的 52 个用例中 5 通过、47 失败，失败均为 `Failed to get matching snapshots: Timed out while evaluating UI query` 或 `Timed out while evaluating UI query`；`uitest-xcresult-53256993902`（59,461,404 bytes）已上传。同 run 暴露的两个 CI 缺陷由 `cbce797f` 修复（见下节） |
| 2027-01-02 | `cbce797f` | CI `Static Analysis` + `Build and Test`（浅克隆安全的增量格式门禁、`Static Analysis` 超时 3→10 分钟） | 同上 | **通过** | [run 53257846709](https://github.com/Serendipity-026/ImageGallery/actions/runs/53257846709)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success（`UI Test (manual)` 按预期 skipped）；`scripts/lint-swift-format.sh` 在 depth=1 浅克隆下验证 `--changed-since` 可发现变更文件、`--head-commit` 无父提交时安全跳过 |
| 2027-01-02 | `af2c50c8` | CI `Static Analysis` + `Build and Test`（DiskBrowser WIP 清理：增量格式门禁首次对 14 个触碰 Swift 文件真实执行 + zh-Hans/en 两配置 `ImageGalleryTests`） | 同上 | **通过** | [run 53274124271](https://github.com/Serendipity-026/ImageGallery/actions/runs/53274124271)：`Lint changed Swift files` 输出 `Linting 14 Swift file(s)` 后通过（修复前该门禁在浅克隆下静默空跑），`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`complexity-budgets.json` 候选 86→84 |
| 2027-01-02 | `1f939269` | CI `Static Analysis` + `Build and Test`（DiskBrowser 清理运行时记录） | 同上 | **通过** | [run 53275620923](https://github.com/Serendipity-026/ImageGallery/actions/runs/53275620923)：全部 job success |
| 2027-01-02 | `32d07a85` | CI `Static Analysis` + `Build and Test`（旧仓库地址迁移；`SettingsLinks` 与 `Wave1A11yCrashTests` 断言同步） | 同上 | **通过** | [run 53278103711](https://github.com/Serendipity-026/ImageGallery/actions/runs/53278103711)：全部 job success；该 run 的覆盖率基线为 `ImageGallery.app` 40.59%（27,416 / 67,538），作为 `scripts/coverage-baseline.json` 的门禁基准 |
| 2027-01-02 | `818fbf58` | 本机可交互图形会话 UI 冒烟（`scripts/run-ui-smoke.sh`，8 个主链路用例） | MacBook Air（arm64）/ macOS 27.3.1 (26C91) / Xcode 27.3 (27C47)，Terminal.app | 用例 8/8 通过（136.6 s）；`xcodebuild` 整体非零（首配置 runner 启动超时，重试后跑完） | 见下节「本机可交互图形会话 UI 冒烟」；结果包 `Smoke.xcresult` 记录 9 个 test run：English 配置 8 passed / 0 failed，Simplified Chinese 配置 1 failed（runner 初始化失败，非用例断言） |
| 2027-01-02 | `c608d1e2` | 本机可交互图形会话 UI 冒烟重跑（修复脚本后；8 个用例 × `Simplified Chinese` / `English` 两配置） | 同上（Terminal.app） | **通过** | `Smoke.xcresult` 结果 `Passed`：16 个 test run（Simplified Chinese 8 passed、English 8 passed，0 failed / 0 skipped）；测试会话 18:44:33–18:49:13（280 s，两配置各 139.6 s / 138.6 s），日志含 `** TEST EXECUTE SUCCEEDED **`；命令输出 `PASS: UI smoke 通过` |
| 2027-01-02 | `52b260e7` | CI `Build and Test`（Swift 6 语言模式切换：10 个配置 5.9→6.0） | `macos-26-intel` / Xcode 26.6 | 失败（编译期编译器崩溃） | [run 53297676395](https://github.com/Serendipity-026/ImageGallery/actions/runs/53297676395)：`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` success；`Build and Test` 在 `MediaPlaybackControls.swift` IRGen 阶段 `swift-frontend` 栈溢出崩溃（`report_size_overflow`，生成 `@isolated(any)` 闭包 reabstraction thunk）；修复 `6478221f` |
| 2027-01-02 | `6478221f` | CI `Build and Test`（闭包改写 1/2） | 同上 | 失败（编译期编译器崩溃，位置转移） | [run 53298420075](https://github.com/Serendipity-026/ImageGallery/actions/runs/53298420075)：崩溃移至 `BatchPhotoInfoInspectorView.swift`（`Date` 的 `Binding` setter 传入闭包值）；修复 `eb5b4b7c` |
| 2027-01-02 | `eb5b4b7c` | CI `Static Analysis` + `Build and Test`（闭包改写 2/2；Swift 6 下首次完成构建与双配置单测） | 同上 | 部分通过（`Build and Test` success；`Static Analysis` 失败） | [run 53299057762](https://github.com/Serendipity-026/ImageGallery/actions/runs/53299057762)：`Build and Test` success（Swift 6 编译 app/扩展/NativeHost/Tests/UITests，双配置 `ImageGalleryTests` 通过）；`Static Analysis` 失败：`BatchPhotoInfoInspectorView.membershipMenu` 因格式化行数 37→38 触发复杂度预算；修复 `cfcd1431` |
| 2027-01-02 | `cfcd1431` | CI `Static Analysis` + `Build and Test`（Swift 6 语言模式最终状态；拆分 `membershipMenu` helper，复杂度预算 83） | 同上 | **通过** | [run 53299886949](https://github.com/Serendipity-026/ImageGallery/actions/runs/53299886949)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped；实验分支 `codex/swift6-workaround` 快进后删除 |
| 2027-01-02 | `279ff967` | CI `Static Analysis` + `Build and Test`（UI 冒烟两配置验证记录、发布清单与 R-01 状态同步） | 同上 | **通过** | [run 53294041206](https://github.com/Serendipity-026/ImageGallery/actions/runs/53294041206)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `bab4a37f` | CI `Static Analysis` + `Build and Test`（Swift 6 迁移验证记录文档） | 同上 | **通过** | [run 53302402345](https://github.com/Serendipity-026/ImageGallery/actions/runs/53302402345)：全部 job success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `4c5f3308` | CI `Static Analysis` + `Build and Test`（审查落地状态表同步） | 同上 | **通过** | [run 53304924026](https://github.com/Serendipity-026/ImageGallery/actions/runs/53304924026)：全部 job success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `dab34da3` | CI `Static Analysis` + `Build and Test`（大测试文件拆分 11 个文件 + `run-ui-smoke.sh --suite` 套件入口；`Lint changed Swift files` 对 11 个触碰 Swift 文件真实执行；zh-Hans/en 两配置 `ImageGalleryTests`） | 同上 | **通过** | [run 53305803948](https://github.com/Serendipity-026/ImageGallery/actions/runs/53305803948)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `6e79556d` | CI `Static Analysis` + `Build and Test`（ViewModels 注释/文件头偿还 25 文件；`Lint changed Swift files` 覆盖 25 文件；comment-style 基线 554→349；复杂度预算 82） | 同上 | **通过** | [run 53306259377](https://github.com/Serendipity-026/ImageGallery/actions/runs/53306259377)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `0722f7b2` | CI `Static Analysis` + `Build and Test`（SPM 模块化可行性评估文档与索引；文档头 33、相对链接 2,481） | 同上 | **通过** | [run 53306424512](https://github.com/Serendipity-026/ImageGallery/actions/runs/53306424512)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped |
| 2027-01-02 | `87d70337` | CI `Static Analysis` + `Build and Test`（Services 层注释/文件头偿还 44 个基线文件 + 整层 `swift-format` 53 个 Swift 文件；`Lint changed Swift files` 覆盖 53 文件；comment-style 基线 349→305；复杂度预算 82→70） | `macos-26-intel` / Xcode 26.6 | **通过** | [run 53311858110](https://github.com/Serendipity-026/ImageGallery/actions/runs/53311858110)：`Build and Test`、`Static Analysis`、`Bug Pattern Scan`、`Browser Extension Tests` 均 success；`UI Test (manual)` 按预期 skipped |

## Swift 6 语言模式迁移的 CI 工具链问题

2027-01-02 将 `SWIFT_VERSION` 切到 6.0 后，本地 Xcode 27.3（arm64 与 x86_64 目标）干净编译 0 诊断，但 `macos-26-intel` / Xcode 26.6 在 IRGen 阶段崩溃（`swift-frontend`，`report_size_overflow` in `SmallVectorBase::grow_pod` / `SyncCallEmission::setArgs`）。崩溃在被迫生成的 `@isolated(any) @Sendable (T, Actor?) -> ()` → `(T) -> ()` reabstraction thunk，触发条件是 SwiftUI `Binding(get:set:)` 的 setter 传入方法引用或闭包值（T 分别为 `Float` 与 `Date`）。两次等价改写（`6478221f` 的 `MediaPlaybackControls.swift`、`eb5b4b7c` 的 `BatchPhotoInfoInspectorView.swift`）后 `Build and Test` 在 Swift 6 下通过；再把格式化引起的 `membershipMenu` 复杂度行数增长拆成 `membershipMenuControl`/`membershipMenuButton` 并移除预算条目（`cfcd1431`）后全绿。完整记录见 [Swift 6 语言模式迁移记录](swift6-language-mode.md)。

## 本机环境限制记录

2027-01-02 在本机尝试 `scripts/run-ui-smoke.sh`：默认构建在当前 Xcode 27.3 环境因 Swift 宏插件沙盒返回 malformed response 而失败；追加 `OTHER_SWIFT_FLAGS='-disable-sandbox'` 后 `build-for-testing` 成功，但 `test-without-building` 的 UI runner 在建立连接前 `signal abrt`（exit 65）。这是本机测试会话限制（与项目既有记录一致），UI 冒烟仍需在可交互图形会话执行。

2027-01-02 傍晚在你自己登录的 Terminal.app 可交互图形会话重跑同一提交（命令 `IG_WORK_DIR=/tmp/ig-ui-smoke-20270102 scripts/run-ui-smoke.sh --keep`），此前在 agent shell 中的 Swift 宏插件沙盒与 runner `signal abrt` 均未复现：`build-for-testing` 成功（未加 `-disable-sandbox`），UI runner 正常启动并执行用例。两者的差异来自启动会话的上下文（终端/桌面会话具备 TCC 与窗口服务器访问），不是产品缺陷；agent shell 中的失败仅代表该执行环境受限。

## 本机可交互图形会话 UI 冒烟

2027-01-02 在 MacBook Air（arm64）、macOS 27.3.1 (26C91)、Xcode 27.3 (27C47) 的 Terminal.app 会话执行 `scripts/run-ui-smoke.sh`，目标提交 `818fbf58`，工作目录 `/tmp/ig-ui-smoke-20270102`：

- 构建：`build-for-testing` 成功（18:16 起，DerivedData 位于工作目录；无需 `-disable-sandbox`）。
- 用例：8 个冒烟用例全部通过，`Executed 8 tests, with 0 failures (0 unexpected) in 136.623 seconds`（18:19:04–18:21:21）。`Smoke.xcresult` 记录 9 个 test run：`English` 配置 8 passed / 0 failed，`Simplified Chinese` 配置 1 failed，失败项为 `ImageGalleryUITests-Runner (84026)` 的启动错误 `The test runner failed to initialize for UI testing. (Underlying Error: Timed out while enabling automation mode.)`——第一个 runner 在 18:17:26 启动后等待自动化模式 60 s 超时，`xcodebuild` 自动拉起第二个 runner（84297）并从 `English` 配置继续跑完 8 个用例；简化中文配置未实际执行用例。
- 脚本缺陷：`xcodebuild` 因 runner 初始化失败以非零退出，脚本进入 FAIL 分支打印 `exit $status，日志: ...` 时，macOS 自带的 bash 3.2 在 UTF-8 locale 下把紧跟变量的全角标点并入变量名（报 `status?: unbound variable`，实际变量名含 `，` 的字节），`set -u` 直接中止（exit 127），PASS 分支的 `$RESULT_BUNDLE）` 同样有该问题。已改为 `${...}` 花括号形式并新增 `scripts/tests/test_shell_script_contracts.py` 防止回归；修复后需重跑确认两个测试配置都实际执行。
- 重跑（2027-01-02 18:44–18:49，提交 `c608d1e2`，工作目录 `/tmp/ig-ui-smoke-20270102-rerun`，脚本已修复）：`build-for-testing` 成功，`xcodebuild` 依次执行 `Simplified Chinese` 与 `English` 两个测试计划配置，各 8 个用例全部通过（139.6 s / 138.6 s，合计 16 个 test run，0 failed / 0 skipped），`Smoke.xcresult` 结果 `Passed`，日志含 `** TEST EXECUTE SUCCEEDED **`，脚本输出 `PASS: UI smoke 通过`；首次运行出现的 `automation mode` 启动超时未再复现。
- 结论：在交互式图形会话中 XCUITest 可正常执行（agent shell 中的 `signal abrt` 属于该执行环境的会话限制）；修复脚本后两配置均实际执行并通过，UI 冒烟主链路 8 个用例在 `c608d1e2` 上完整通过。结果包与 DerivedData 位于 `/tmp`（约 0.78 GB），记录归档后已清理，未入库。

## 托管 runner 执行完整 UI 套件的结论

2027-01-02 通过 `workflow_dispatch`（`ui_tests=true`）在 `macos-26-intel` / Xcode 26.6 上执行 `UI Test (manual)`（run 53256993902，提交 `035c280a`）。job 运行满 `timeout-minutes: 120` 后被取消，套件尚未跑完（停在 `FilterPanelUITest.test_mediaKindsFitOneRowAndSupportMultipleChoices`，该用例 07:54:58Z 开始）；此前已完成的 52 个用例中 5 个通过、47 个失败，47 个失败的日志报错全部是 `Failed to get matching snapshots: Timed out while evaluating UI query` 或 `Timed out while evaluating UI query`，单个用例耗时约 120 s。取消后 `Upload UI test result bundle`（`if: always()`）仍成功上传了 `uitest-xcresult-53256993902`（59,461,404 bytes）。结论与 2026-12-01 的记录（run 46475629613：17 通过 / 27 失败、命中 60 分钟上限）一致：托管 runner 没有可交互桌面会话，完整 UI 套件既跑不完、失败也不反映产品缺陷，**不能作为 UI 门禁**；`ui_tests=true` 仅保留为诊断入口，UI 冒烟与完整套件仍需在可交互图形会话的机器上执行。

该 run 同时暴露并修复了两个 CI 缺陷（提交 `cbce797f`）：(1) `actions/checkout` 默认 depth=1，`git diff "$REF...HEAD"` 因 `no merge base` 失败却被进程替换吞掉，push 路径的增量格式门禁实际从未检查任何文件；手动 dispatch 时退回 `--head-commit` 又把浅克隆的 HEAD 当根提交，对整棵历史格式欠账的树执行 lint 导致失败。改为两树直接对比（`git diff "$REF" HEAD`）、diff 失败显式退出、`--head-commit` 无父提交时跳过，并在 `workflow_dispatch` 明确跳过增量门禁（dispatch 只复跑已有提交，格式已在 push/PR 验证）；(2) `Static Analysis` 的 `timeout-minutes: 3` 过紧（历史耗时 112–122 s，该 run 在门禁刚打印 `PASS` 后被取消），已放宽到 10 分钟。

## 本机与 CI 工具链差异

本地 Xcode 27.3 接受 `private var` 存储属性的成员构造器合成，而 CI 的 Xcode 26.6 将其判为 `private`；同时 26.6 在严格并发下把测试目标对全局可变标志的访问判为错误。以 CI 工具链为准；本地通过不等于 Xcode 26.6 通过。
