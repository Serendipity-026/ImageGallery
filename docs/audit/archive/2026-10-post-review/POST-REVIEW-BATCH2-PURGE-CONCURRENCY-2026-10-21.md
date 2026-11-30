# 第二批跟进：共享原片并发删除排队

日期：2026-10-21。第二批继续进行，浏览器扩展功能开发保持暂停。

## 已复现问题

同一容器的两个窗口同时永久删除不同照片记录，而两条记录引用同一个原图。旧实现都在暂存前看到对方是存活引用，因此各自跳过文件暂存；两个数据库提交成功后，原图无引用但仍残留。

项目外真实生产服务探针连续 12 轮均复现文件残留：`concurrent-purge-before.log` 为 **369 PASS、12 FAIL，exit 1**。失败断言属于一个并发缺陷，不是 12 个独立问题。该路径不是原片误删，但会导致磁盘空间和隐私清理预期不成立。

## 实现

位置：`ImageGallery/Services/RecycleBinService.swift`，`purgeAll`、`purgeSelectedIDs` 和文件私有 `PermanentDeletionQueue`。

- 同一 ModelContainer 的永久删除按 FIFO 异步取得所有权，覆盖预检、文件暂存、保存、失败恢复与清理期间的所有挂起点。
- 请求入队前只捕获照片 UUID；取得所有权后重新读取持久引用，避免排队期间持有的模型属性已失效。
- 不以主线程阻塞等待；其他容器不共用该队列。成功、失败、取消均通过 defer 交接所有权。
- 已取消的等待请求在轮到后立即退出，不执行文件或数据库操作。取消不强行打断前一个事务的恢复；因此不是“等待立刻结束”的承诺。
- 原有草稿检查、暂存后引用重检、独立上下文回滚、撤销失效和版本保留策略继续生效。

## 已验证结果

证据均在 `/private/tmp/ImageGallery-review-20261020.gJ9Umh/`，不写入项目测试源码。

- `concurrent-purge-after.log`：**381 PASS、0 FAIL，exit 0**；原先 12 轮失败全部转为通过，最后一个引用删除后原图确实移除。
- `concurrent-purge-final.log`：**395 PASS、0 FAIL，exit 0**；补充等待请求取消、当前事务保存失败、同一照片重复请求，以及失败/取消后的下一次删除可继续。取消或失败时存活引用及原图仍保留；磁盘子进程重开检查仍通过。
- `rotation-after-purge-queue.log`：**63 PASS，exit 0**；旋转、删除、历史版本恢复联测通过。
- `concurrent-purge-debug.log`：未签名 Debug 构建 **BUILD SUCCEEDED，exit 0**。
- `concurrent-purge-release.log`：未签名 Release 构建 **BUILD SUCCEEDED，exit 0**；仅已知 AppIntents 元数据跳过提示。
- `concurrent-purge-static.log`：五项静态扫描 exit 0，整体 gate PASS；`concurrent-purge-release-gate.log`：11 项发布配置检查通过；`git diff --check` 通过。
- 按代码复核规范对本次新增队列做独立只读复核：未发现可证实的 Critical、Important 或 Minor 问题；确认 defer 覆盖失败/恢复路径、FIFO 交接保留占用状态、等待后不再读取传入 Photo 属性。该复核不是额外运行测试，也不扩大已验证范围。

以上为隔离数据和生产服务检查，不等同于实际双窗口点击、多操作系统、签名沙箱、公证或性能验收。未启动真实用户图库。此队列只协调同一容器的永久删除，不声称序列化所有其他写入；已有暂存后门禁仍承担外部引用变化的保护。实例锁和统一容器是现有应用的运行前提。

下一步仍为新旋转入口接入及第二批实际界面验收；第二批不提前关闭，第三批尚未进入。
