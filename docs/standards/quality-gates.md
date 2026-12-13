---
id: STANDARD-QUALITY-GATES
title: 分级验证
type: standard
status: active
version: 1.0
created: 2026-12-13
updated: 2026-12-13
scope: 工程维护
---

# 分级验证

在仓库根执行下列命令。失败先保留日志和结果包，修复后使用新的运行编号。记录提交、环境、失败项和跳过原因。

| 等级 | 命令 | 适用范围 |
|---|---|---|
| Quick | `scripts/verify.sh quick` | 文档或脚本调整，执行静态检查、扫描器自测与扩展脚本测试 |
| Standard | `scripts/verify.sh standard` | Swift 改动，在 Quick 上增加测试构建、单元、集成和性能基线 |
| Full | `scripts/verify.sh full` | 结构变更、跨窗口、文件事务、视觉交互或阶段交付，增加完整 UI、Release 和本地发布检查 |

改动涉及 UI 时开发期间另跑对应 UI 类。Full 使用有图形会话的 Mac，键盘导航开启，避免干扰焦点。Swift 编译警告阻止通过。工具自身的提示按来源单独审查。签名、实机权限、真实资料库性能和公证需单独举证。运行详情见[测试指南](../../TESTING.md)。
