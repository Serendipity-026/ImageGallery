# V6.95.0 Sandbox Regression Test Checklist

> **日期**: 2026-06-27
> **对应 audit item**: C7
> **触发原因**: V6.95.0 启用 App Sandbox (C1) + Hardened Runtime (C2) + entitlements (user-selected.read-write + bookmarks.app-scope) — 之前 release binary 是裸跑,这些行为从未在真机验证
> **必须人工执行**: 沙盒 + TCC 行为无法在 CI/headless 验证,需真机点击 30-60 分钟
> **重要性**: **🔴 CRITICAL** — 不通过 = 不能 tag v1.0.0,公证后 Gatekeeper 仍可能误判

## 前置

- [ ] macOS 15.5+ 机器 (deployment target)
- [ ] Xcode 16.4+ (项目用 `objectVersion = 77` / Xcode 16 file-system-synced)
- [ ] 从 `master` 拉最新, **本地 archive** (不要 test build, sandbox 只对 archive 生效)
  ```bash
  xcodebuild -project ImageGallery.xcodeproj \
    -scheme ImageGallery \
    -configuration Release \
    -archivePath build/ImageGallery.xcarchive \
    CODE_SIGN_IDENTITY="-" \
    CODE_SIGN_STYLE=Manual \
    DEVELOPMENT_TEAM="" \
    clean archive
  ```
- [ ] 找到生成的 `build/ImageGallery.xcarchive/Products/Applications/ImageGallery.app`
- [ ] **第一次运行**: 看到 "ImageGallery 想访问您文件中的图片" 之类的 TCC 提示, 点 **好**

## 测试场景 (7 项)

### ✅ Test 1: Open panel 选图 (走 user-selected.read-write)
- [ ] 启动 app
- [ ] 工具栏点 **导入** (或 ⌘O)
- [ ] 选 1 张图片 → 导入成功
- [ ] 选 5 张图片 → 全部导入成功
- [ ] **观察**: 是否有 TCC 提示,允许后是否仍然被拒
- [ ] **预期**: 第一次会弹 TCC 提示一次,后续不再弹

### ✅ Test 2: 拖拽导入 (走 user-selected.read-write 替代路径)
- [ ] 从 Finder 拖 1 张图片到 grid
- [ ] 拖 5 张同时
- [ ] **预期**: 拖入立即响应,自动开始导入

### ✅ Test 3: 批量重命名 (V4.36.x batch rename)
- [ ] 多选 3 张照片
- [ ] File 菜单 → 批量重命名 (⌘⇧R) 或工具栏按钮
- [ ] 输入模板 → 确认
- [ ] **预期**: 重命名成功,文件实际 move 到 Application Support/ImageGallery/Photos/
- [ ] **检查**: Application Support 路径下文件数 = 导入数

### ✅ Test 4: 移到回收站 (V3.6 soft delete)
- [ ] 选 1 张照片
- [ ] Delete 键 或 工具栏回收站按钮
- [ ] **预期**: 照片从图库消失,出现在「回收站」分类
- [ ] **预期**: Application Support/ImageGallery/Photos/ 下文件**还在** (软删)
- [ ] 30 天后 (或修改 retentionDays) 才永久删除

### ✅ Test 5: 永久删除 (绕过回收站)
- [ ] 在回收站里选 1 张
- [ ] 右键 → 永久删除
- [ ] **预期**: 照片从数据库消失,**文件**也从 Application Support 删掉
- [ ] **检查**: Application Support 下文件数 -1

### ✅ Test 6: File → Open Recent 揭示
- [ ] File 菜单 → Open Recent
- [ ] 应该看到刚导入的照片列表 (最多 20 个)
- [ ] 点一项
- [ ] **预期**: Finder 弹出并选中该文件 (在 Application Support 路径)
- [ ] **预期**: **不需要** TCC 提示 (NSWorkspace.activateFileViewerSelecting 走 user-selected scope)

### ✅ Test 7: 导出
- [ ] 选 1 张照片
- [ ] File 菜单 → 导出 (或右键 → 导出)
- [ ] 选保存位置
- [ ] **预期**: 第一次保存会弹 TCC 提示,允许后导出成功
- [ ] **预期**: 导出文件可在新位置正常打开

## 失败处理

| 现象 | 原因 | 修法 |
|---|---|---|
| TCC 提示**重复弹** (每次操作都弹) | user-selected scope 没正确传递 | 检查 ImageImporter 走 `URL.startAccessingSecurityScopedResource()` |
| 拖拽**无反应** | 沙盒下 drag-drop 需要 entitlement 配合 | 检查 pbxproj `com.apple.security.files.user-selected.read-write = true` |
| Open Recent **点不开** | NSWorkspace.activateFileViewerSelecting 不需要额外 scope,但需文件还在 | 验证 Application Support 下文件存在 |
| 批量重命名 **静默失败** | PhotoStorage.importFile 失败被吞 | 看 Console.app filter `com.iridescent.ImageGallery` 找错误 |
| 导出 **保存对话框选不到外置盘** | user-selected.read-write 不含外置盘 | 改 entitlements 加 `com.apple.security.files.external-storage.read-write` (后续 PR) |

## 通过标准

- 7 项全部 ✅
- Console.app 无 `subsystem = com.iridescent.ImageGallery` 的 error/critical 级日志
- `~/Library/Application Support/ImageGallery/Photos/` 下文件数 = (导入数 - 永久删除数)

## 报告模板

```markdown
## V6.95.0 sandbox 回归测试

- 测试日期: YYYY-MM-DD
- macOS 版本: XX.Y.Z
- 设备: MacBook Pro/Air (chip)

### 结果
- [ ] Test 1 Open panel: PASS / FAIL (说明)
- [ ] Test 2 拖拽: PASS / FAIL
- [ ] Test 3 批量重命名: PASS / FAIL
- [ ] Test 4 移到回收站: PASS / FAIL
- [ ] Test 5 永久删除: PASS / FAIL
- [ ] Test 6 Open Recent: PASS / FAIL
- [ ] Test 7 导出: PASS / FAIL

### 总结
- 7/7 PASS: 可 tag v1.0.0
- < 7: 修 bug 后重测
```

## 完成后

回报结果给我 (assistant),据此:
- 7/7 PASS → 我帮您 `git tag v1.0.0 && git push --tags` → GitHub Actions 自动 archive + notarize + GH release
- 有 FAIL → 我修对应 code,可能需 entitlement 加 key (外置盘 case),再走一轮 7 项
