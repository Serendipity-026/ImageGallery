# 06 · 列表与批量整理

最新基线见[整体体验验收与设计冻结](freeze/README.md)和[三语实窗对照](freeze/index.html)。下文记录首轮结果。

2026-12-26 · NP-1906 · 产品一致性与减法首轮。使用隔离图库，简中 Debug。对照[最初审视](../../../reviews/ImageGallery-product-scope-2026-12-26.md)和[测试摘录](checks.txt)。

## 多选规则

每行按自己的值绘制。点击已选项时，整组有共同值且再次点击该值才清除。混合时统一为所点值。点击选区之外的文件时先转为单选，再操作。多选评分提示直接给出动作和数量，避免只报一个文件名。

| 起始值 | 操作 | 结果 |
|---|---|---|
| 三星、二星 | 在第一项点第三颗星 | 网格、列表和批量详情均为三星 |
| 三星、三星 | 再点第三颗星 | 两项清零 |
| 红、蓝 | 在第一项重新选红 | 网格、列表均为红色 |
| 混合值统一后 | 网格按 ⌘Z | 分别恢复三星与二星、红与蓝 |

未选中的第三项保持不变。单选星级、已选项重复点击、跨查看器回显沿用既有交互。右键菜单中的明确赋值命令和数字快捷键仍按所指定的分值执行。网格紧凑菜单也按整组共同值显示勾选，未单独实点窄格菜单。

[网格](../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/Cell/NativePhotoCollectionItem+Metadata.swift)和[列表](../../../../ImageGallery/Scenes/MainWindow/Workspace/Shell/ListTimeline/PhotoListView.swift)共用[动作判断](../../../../ImageGallery/Scenes/MainWindow/Workspace/Grid/NativePhotoContextMenuActions.swift)。展示时每次构建选择上下文只计算一次共同评分，执行时重新读取有效选区。没有更改写入和撤销机制。

## 文件与素材

| 改动前 | 改动后 |
|---|---|
| ![混合文件被称为照片](../product-review-2026-12-26/formats-rename.png) | ![按文件数重命名](formats-rename.png) |
| ![尺寸不适用时仍显示混合](../product-review-2026-12-26/formats-batch.png) | ![选择摘要与总大小](formats-batch.png) |
| ![点击第三星后清空](../product-review-2026-12-26/mixed-list-after.png) | ![统一为三星及红色色标](mixed-list-unified.png) |

PNG、MP4、M4A、PDF 和 Markdown 混选时，详情显示「所选素材」，重命名显示「重命名 5 个文件」。预览只列前三个示例，后缀说明总数。测试预览后取消，不执行文件改名。尺寸只有在整个选择均适用时显示，保留总大小。图片专属能力仍使用图片用语。

## 列表画布

| 改动前 | 改动后 |
|---|---|
| ![五项下方空白条纹](../product-review-2026-12-26/numeric-list.png) | ![五项混排](numeric-list.png) |

保留原生表格和列对齐。用视口高度和缩略图高度估算铺满所需行数，达到阈值后启用原生交替背景。此阈值偏保守，接近一屏时可能已有滚动而尚未开启条纹。没有增加偏好项。

| 浅色 3 项 | 浅色 60 项 |
|---|---|
| ![短列表](short-list.png) | ![滚动列表](long-list.png) |
| ![全选三项](short-list-selection.png) | ![全选六十项](long-list-selection.png) |

两组从文件大小单元格进入，⌘A 全选后打开详情，核对项数并关闭。初次测试直接点击辅助功能行容器失败，按列表外框定位又点到侧栏，改用实际单元格后通过。两次测试共 11 项定向 UI 用例通过，单元与集成测试零失败，Time Machine 属性按已有条件跳过。三语编译资源核验 1341 键，术语核验 156 键。缩放组、窄窗列宽和全选底色的后续复核见[工作区减法](workspace/README.md)。

## 复跑

从含 ImageGallery.xcodeproj 的目录执行。测试涉及键盘与辅助功能属性，尚未听测 VoiceOver。此轮不覆盖重启持久化、全部语言的实窗、超大图库或完整发布验证。

```bash
xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryTests \
  -only-testing:ImageGalleryUITests/PhotoColorLabelUITest \
  -only-testing:ImageGalleryUITests/MixedViewerSequenceTests/testMixedActions \
  -only-testing:ImageGalleryUITests/MixedViewerSequenceTests/test_listMetadataColumnsStayAlignedAcrossMedia \
  -only-testing:ImageGalleryUITests/BatchInfoInspectorUITest/test_multipleSelectionOpensAnInWindowBatchInspectorDrawer \
  -only-testing:ImageGalleryUITests/FormDialogUITest/test_batchRenameValidatesInputAndCancels \
  -only-testing:ImageGalleryUITests/ShortListSelectionUITest \
  -only-testing:ImageGalleryUITests/LongListSelectionUITest
```
