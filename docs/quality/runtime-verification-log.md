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
| 2027-01-02 | `9f3f5b26` | CI `Build and Test` | GitHub Actions `macos-26-intel` / Xcode 26.6 | 失败（Build） | [run 53243243728](https://github.com/Serendipity-026/ImageGallery/actions/runs/53243243728)：`PhotoThumbnailBadgeSurface` 的 memberwise 构造器在 Xcode 26.6 下为 `private`；修复提交 `672b767c` |

## 本机环境限制记录

2027-01-02 在本机尝试 `scripts/run-ui-smoke.sh`：默认构建在当前 Xcode 27.3 环境因 Swift 宏插件沙盒返回 malformed response 而失败；追加 `OTHER_SWIFT_FLAGS='-disable-sandbox'` 后 `build-for-testing` 成功，但 `test-without-building` 的 UI runner 在建立连接前 `signal abrt`（exit 65）。这是本机测试会话限制（与项目既有记录一致），UI 冒烟仍需在可交互图形会话或 `workflow_dispatch` 的托管 runner 上执行。
