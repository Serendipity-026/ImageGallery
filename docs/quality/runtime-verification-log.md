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

记录候选提交在 CI 与发布前实际执行运行时测试的结果：`test` workflow 的 `Build and Test` job（`ImageGalleryTests` 按 `ImageGallery.xctestplan` 的 `Simplified Chinese` 与 `English` 两个配置各运行一次）和可交互图形会话中的 `scripts/run-ui-smoke.sh`。静态门禁全绿不能替代本表；PR 与发布记录须附 run URL 与 `xcresult-<run_id>` artifact。失败项保留失败阶段与后续修复提交。

| 日期 | 提交 | 验证类型 | 环境 | 结果 | 证据 |
|---|---|---|---|---|---|
| 2027-01-02 | `9f3f5b26` | CI `Build and Test` | `macos-26-intel` / Xcode 26.6 | 失败（Build） | run 53243243728：`PhotoThumbnailBadgeSurface` 的成员构造器在 Xcode 26.6 下为 `private`；修复 `a5b8ddda` |
| 2027-01-02 | `b1cfbee6` | CI `Build and Test` | 同上 | 失败（Build） | run 53244816249：`DialogFooter`、`FeedbackSurface` 同为私有存储属性派生私有构造器；修复 `5c12f9dd` |
| 2027-01-02 | `5c12f9dd` | CI `Static Analysis` + `Build and Test` | 同上 + `ubuntu-latest` | 失败（静态门禁 + 测试编译） | run 53245566824：`GalleryStateMatrix.column` 因格式化变成复杂度候选；`Phase6PresentationPolicyTests` 的全局可变标志在严格并发下报错；修复 `2a469299` |
| 2027-01-02 | `2a469299` | CI `Static Analysis` + `Build and Test` | 同上 | 失败（测试编译） | run 53246891883：`DocumentPageThumbnailComposerTests` 的 `#require` 宏与 `color(of:)` 冲突；修复 `cc475af9` |
| 2027-01-02 | `cc475af9` | CI `Build and Test` | 同上 | 失败（运行时断言，1454 测试 7 项失败） | run 53248141563：已移除偏好初始化时被写回（8 个键）、英文配置下断言写死中文或假设、PDF 离屏缩放视口；修复 `5c20ba1b`、`8afedb43`、`c29f919e` |
| 2027-01-02 | `5c20ba1b` / `8afedb43` | CI `Build and Test` | 同上 | 失败（仅 PDF 缩放视口测试） | run 53249947164、53251303858：仅 `snapshotGeometryChangesWhenThePDFZoomChanges` 失败 |
| 2027-01-02 | `c29f919e` | CI `Static Analysis` + `Build and Test`（增量格式检查 + build + zh-Hans/en 两配置 `ImageGalleryTests` + 覆盖率） | `macos-26-intel` / Xcode 26.6 | **通过** | [run 53253096492](https://github.com/Serendipity-026/ImageGallery/actions/runs/53253096492)：`Build and Test` success（`Lint changed Swift files`、`Build`、`Unit Tests (full ImageGalleryTests target)`、`Coverage report` 均 success）与 `Static Analysis` success；产物 `xcresult-53253096492`、`coverage-53253096492`、`static-analysis-53253096492` |

## 本机环境限制记录

2027-01-02 在本机尝试 `scripts/run-ui-smoke.sh`：默认构建在当前 Xcode 27.3 环境因 Swift 宏插件沙盒返回 malformed response 而失败；追加 `OTHER_SWIFT_FLAGS='-disable-sandbox'` 后 `build-for-testing` 成功，但 `test-without-building` 的 UI runner 在建立连接前 `signal abrt`（exit 65）。这是本机测试会话限制（与项目既有记录一致），UI 冒烟仍需在可交互图形会话或 `workflow_dispatch` 的托管 runner 上执行。

## 本机与 CI 工具链差异

本地 Xcode 27.3 接受 `private var` 存储属性的成员构造器合成，而 CI 的 Xcode 26.6 将其判为 `private`；同时 26.6 在严格并发下把测试目标对全局可变标志的访问判为错误。以 CI 工具链为准；本地通过不等于 Xcode 26.6 通过。
