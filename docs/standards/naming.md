---
id: STANDARD-NAMING
title: 文件命名与归档
type: standard
status: active
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: 工程维护
---

# 文件命名与归档

Swift 主文件以类型名命名，扩展采用 Type+Responsibility.swift，测试采用 SubjectTests.swift。按业务归属放置，跨场景复用并确认依赖方向后才提升到共享层。

长期入口用小写英文短横线，文件名不带日期。阶段记录与证据保留原编号和日期。重命名时检查脚本、Markdown、Xcode 资源与测试夹具。构建中间产物和本机恢复包留在版本库外。

| 原入口 | 当前入口 |
|---|---|
| docs/audit/PHOTOS-NATIVE-POLISH-PLAN-2026-07-15.md | [主计划](../plans/master-plan.md) |
| docs/design/PROJECT-DESIGN-BOOK-2026-08-01.md | [设计总册](../design/product-design.md) |
| docs/design/DESIGN-SYSTEM-2-2026-12-13.md | [设计系统](../design/design-system.md) |
