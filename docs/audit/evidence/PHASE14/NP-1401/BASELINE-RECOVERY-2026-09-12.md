# NP-1401 基线恢复证据

> 完成日期：2026-09-12

## 结论

NP-1401 已恢复本地化、文档状态和单元测试的可信基线。没有跳过失败用例，也没有放宽搜索正确性断言。

## 修复范围

- 为相簿文件夹、标签总览与胶片带新增的 43 个本地化键补齐缺失语言值，共关闭 95 个 String Catalog 缺失值。
- 文档状态检查改为从设计总册识别 NP-1401，与主计划保持同一当前任务。
- 明确搜索合同：输入期间可防抖替换结果；确认、外部命令与性能基线使用 `setSearchTextImmediately(_:)` 立即更新结果。
- `trimmedSearch` 继续表示用户正在输入的标准化文本；可见照片与缓存只依赖 `presentedSearchText`。
- Settings 采用 740 × 600pt 的稳定三页合同；检查器使用共享的 8/16pt chrome 节奏；时间线将中性细边框与实际选择态分离。

## 验证记录

| 验证 | 结果 |
|---|---|
| `python3 scripts/run-static-analysis.py` | 通过；0 个 production localization 缺失值；文档状态为 `NP-1401 Pending` |
| 搜索定向测试 | 73 通过，0 失败 |
| 设置、检查器、时间线定向测试 | 26 通过，0 失败 |
| 完整 `ImageGalleryTests` | 1,049 通过，1 跳过，0 失败；共 1,050 项 |
| `./script/build_and_run.sh --verify` | Debug 构建通过 |

测试 result bundle：

- `/tmp/ImageGallery-NP1401-search-rerun.xcresult`
- `/tmp/ImageGallery-NP1401-presentation-rerun.xcresult`
- `/tmp/ImageGallery-NP1401-unit.xcresult`

## 后续

下一项为 NP-1402：建立跨页面交互合同，统一单击/双击、多选、键盘、焦点、菜单、撤销和确认语义。
