# 第二批跟进：永久删除后的缓存与导航协调

日期：2026-10-21。状态：生产删除/缓存辅助及纯导航策略隔离回归通过，窗口接入编译通过；第二批仍进行中，扩展开发保持暂停。

## 实现

- 删除前在隔离写上下文捕获 Photo UUID 与 PersistentIdentifier 映射，save 成功后发布 Purge 值，接收窗口不再为获取被删除 UUID 而读取失效 Photo 属性。
- 窗口私有 PhotoRemovalTombstones 按持久 ID 排除已提交删除。照片查询替换、元数据及成员快照替换均经过过滤，较晚到达的旧快照不能重新引入删除项。窗口切换容器时清空旧范围。
- ContentViewModel 同步通知 Grid 清理 allPhotos、已缓存可见/选中照片、单张解析、元数据、成员及概览缓存，再统一失效派生统计。保留其他窗口的未保存编辑，不 save/rollback 其上下文，也不向上下文再次发送重复删除。
- PhotoRemovalReconciliation 是纯值策略：删除当前 Viewer 时优先下一张存活可见照片，末尾退回上一张，删空关闭；同步协调当前单选、键盘和滚动锚点。非 Viewer 多选仅删除受影响 ID，并按可见顺序选择确定的存活范围锚点，保留无关状态。
- 若旧可见缓存有效，按其顺序选择邻近项；否则先过滤删除并重新计算可见集合，再从其中选择回退项，不读取含删除项的失效筛选缓存。
- 不调用 exitImmersive，避免其返回网格逻辑重新选中刚删除的 ID。
- 删除服务文件清理 await 返回后，不再无条件 selection = empty，避免清空用户在清理期间新做的无关选择。

初次 Debug 编译发现纯值策略调用默认主线程隔离的 SelectionState 扩展方法所产生的警告，已改为直接构造值；最终编译不再出现该警告，未改动整个 SelectionState 的隔离合同。

## 验证

删除探针 **257 PASS、0 FAIL，exit 0**（purge-navigation-final.log）。编译生产删除、窗口发布、Tombstones、SelectionState 与纯导航策略，临时内存图库中验证：

- 发布含删除前捕获的持久身份；失败不登记删除排除。
- 老照片查询、老元数据/成员值快照按提交状态过滤。
- 两个已读取模型的上下文保留无关备注，删除后保存第二上下文的备注，不复活照片、元数据或成员。
- 窗口排除状态不自动共享；切换范围 reset 清除旧状态。
- 删除中间连续项、删除最后一项、删空、非 Viewer 多选、无关 Viewer/焦点/锚点保留；范围锚点由可见顺序确定，不使用 Set.first。

既有字段发布回归 26 PASS、0 FAIL、exit 0（cross-window-after-removal.log）；旋转/删除/版本事务回归 63 PASS、exit 0（rotation-after-removal-publication.log）。

这些证据验证生产服务、实际双上下文后续保存、缓存辅助函数及纯值导航决策。**不是完整 GridViewModel 运行联测或真实多窗口图形操作**；Grid 的全部缓存清理接入由源码检查及应用编译确认，不把纯策略测试扩写成渲染/焦点均通过。

最终 Debug/Release 未签名构建均通过（purge-navigation-final-debug.log、purge-navigation-final-release.log）。最终源码五项静态扫描 exit 0、11 项发布配置检查及 git diff --check 通过，见 purge-navigation-final-static.log、purge-navigation-final-static/、purge-navigation-final-release-gate.log。原始证据均位于项目外 `/private/tmp/ImageGallery-review-20261020.gJ9Umh/`。没有新增永久测试 target/源码，没有启动真实图库或开发扩展功能。构建和静态检查不等同于图形窗口、签名产物或性能验收。

## 未完成边界与下一步

- 仍需实际网格/列表/Viewer、多窗口关闭重开、查询重绘、筛选切换、键盘/VoiceOver 验收；并发筛选变化下使用的是最后可用可见顺序，不宣称所有时序已经实测。
- 本轮对“干净的已缓存删除对象 + 无关草稿”的后续保存已验证；纯镜像发布导致的相关脏字段仍由现有草稿门禁保守阻止，尚未解决该状态与真实用户草稿的精确区分。
- 排除记录维持窗口生命周期以抵挡迟到快照，未做大规模连续删除内存/刷新耗时测量，纳入第三批性能验证。
- 任意外部/未订阅写上下文、相同 UUID 被人工重新插入等超出现有运行合同，不由此证明安全；正常新导入使用新 UUID，恢复重启重新建立窗口状态。
- 下一步处理镜像脏状态与真正草稿的协调，完成必要回归后切换新旋转入口；第二批仍未关闭，第三批仍待进入。
