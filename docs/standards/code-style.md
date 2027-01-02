---
id: STANDARD-CODE-STYLE
title: Swift 代码规范
type: standard
status: active
version: 1.1
created: 2026-12-13
updated: 2027-01-01
scope: 工程维护
---

# Swift 代码规范

沿用所在模块的缩进和导入顺序，新增 Swift 使用四空格。类型用 UpperCamelCase，值和函数用 lowerCamelCase，布尔值表达判断，方法名说明副作用。单文件实现用 private，跨文件扩展只开放所需成员。避免仅为测试扩大公开 API。

注释说明数据约束、线程前提和清理顺序。新增文件、文件头与新增或重写的注释使用英文；历史中文注释随重写逐步翻译，用户可见文案只走 `Copy` / String Catalog；测试断言预期文案用 `TestCopy.string("key")` / `TestCopy.format("key", ...)`（必要时用 `TestSystemCopy`），不要写死中文或英文显示文本，显式多语言矩阵与夹具数据除外。每个生产 `@unchecked Sendable` 声明用 `// Sync discipline:` 注明保护共享状态的锁、队列或隔离域；`scripts/check-comment-style.py` 检查新文件头、注释语言与同步纪律。UI 发布在 MainActor，纯映射确认无共享可变状态后才可 nonisolated。异步任务需检查取消及过期结果。区分取消、可恢复错误和阻塞错误，禁止静默忽略持久化失败。日志避免真实路径和凭据。

格式整理与行为修改分开提交。可选的只读格式检查用 `scripts/lint-swift-format.sh`（`swift-format lint --strict`，配置 `.swift-format` 为四空格、120 列），只报告不自动改写。超过 400 行的文件、跨片段累加超过 800 行的类型、60 行的函数、4 层嵌套、10 个分支或 6 个参数是评审提示；类型超限时优先抽出无状态协作对象而不是继续追加片段。先补失败路径测试，再按独立职责提取。审查重复片段前核实快照、迁移兼容与动态入口。
