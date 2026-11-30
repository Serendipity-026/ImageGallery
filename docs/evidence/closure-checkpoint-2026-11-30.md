# 收口检查点：多媒体统一图库改造（2026-11-30）

## 结果

| 项 | 值 |
|---|---|
| 检查点提交 | `98746172` Checkpoint multimedia library refactor |
| 文件数 | 219（191 M + 27 A + 1 D） |
| 行数 | +7,261 / −2,353 |
| 提交前 HEAD | `52eb7ecf` |
| 分支 | codex/worktree-consolidated-2026-07-20（未推送） |
| 备份 | /tmp/ig-pre-checkpoint.patch（16,996 行）、/tmp/ig-pre-checkpoint-staged.patch（2,523 行） |

## 前置条件

- 改造方口头确认暂停，工作树检查无新增写入（最后写入 21:04 前后）。
- 沙箱内 `ps` 不可用（/bin/ps Operation not permitted），进程确认受限；以文件 mtime 为准。
- 使用全新 DerivedData `/tmp/ig-checkpoint-dd`，`OTHER_SWIFT_FLAGS='-disable-sandbox'`。

## 验证结果

| 验证 | 命令 | 结果 |
|---|---|---|
| 构建 | xcodebuild -scheme ImageGallery -destination 'platform=macOS' -derivedDataPath /tmp/ig-checkpoint-dd OTHER_SWIFT_FLAGS='-disable-sandbox' build-for-testing | **TEST BUILD SUCCEEDED** |
| 单元测试 | script -q /dev/null xcodebuild ... test-without-building -only-testing:ImageGalleryTests | 1156 tests / 135 suites，5 issues（详见下） |
| 静态分析 | python3 scripts/run-static-analysis.py | PASS（i18n 0 缺失） |
| 文档链接 | python3 scripts/check-docs-links.py | 98 links all resolve |
| 发布门禁 | ruby scripts/release-gate.rb | 2 failures（C6 ×2） |
| 脚本契约 | python3 -m unittest discover -s scripts/tests -p 'test_*.py' | 116 tests / 7 failures |
| 扩展 DOM | node scripts/tests/picker_dom_test.mjs / web_extension_i18n_test.mjs / safari_popup_test.mjs | 29 / 11 / 全过 |

### 已知红项（均记录在案，转入 F1–F5）

1. 2 个滞后断言：`ImageGalleryTests/ContentViewModelStateTests.swift:191`（期望标题“全部照片”）、`ImageGalleryTests/Phase6PresentationPolicyTests.swift:10`（期望 SettingsLayoutMetrics.minimumContentWidth == 680）。
2. 2 处 C6：`ImageGallery/Scenes/MainWindow/PhotosStyle/Shell/AlbumOverviewView.swift:595`（.task 12 statements）、`.../ListTimeline/PhotoListView.swift:322`（13 statements）。
3. 7 个 Python 契约失败：background 报告文案、V5 声明位置、选择簇挂载、工具栏文档动作、Typography token ×2、设置页间距 token。
4. 单测日志中的 `CoreData: CSIndexErrorDomain -1003` 为测试宿主索引噪声，不影响断言结果。

## 后续

按 docs/audit/MULTIMEDIA-REFACTOR-CLOSURE-COMMIT-MAP-2026-11-30.md 与收口清单推进：F1 门禁修复 → F2 契约更新 → F3 媒体 P1 → F4 schema 简化 → F5 CI 接线，全部绿后再 Release 构建、UI 测试、推送与 tag。

## 复现

```bash
git show --stat 98746172 | tail -5
python3 scripts/run-static-analysis.py
ruby scripts/release-gate.rb
```

> 本检查点是 WIP，不是发布候选；不要在其上直接打 tag。
