---
id: STANDARD-ARCHITECTURE-RULES
title: 模块与状态边界
type: standard
status: active
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: 工程维护
---

# 模块与状态边界

先查[目录地图](../architecture/directory-structure.md)。App 和 Scenes 负责组合，Features 聚合交互，Presentation 管状态。可复用 UI 只接收值和动作。Core 保留稳定的值语义，Domain 表达业务，Services 负责文件、备份和恢复。Core、Services、UI 禁止新增对 Presentation 声明的依赖。

- 偏好设置 rawValue、默认值和像素映射在 Core，显示文案与图标在 UI。修改持久化字段须验证旧值。
- 同一窗口的选择由本窗口持有。异步结果发布前复查会话和对象身份。观察者、文件权限和播放器必须有可重复调用的释放路径。
- 文件复制后、保存前再次核验身份。先保存再跨窗口发布。失败只补偿本次操作，禁止回滚共享上下文中的其他编辑。
- 词法扫描命中时查声明、调用方和测试。需要改变数据库兼容范围时先写决策及恢复测试。现有反向依赖见[健康报告](../quality/engineering-health.md)。
