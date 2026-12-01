# 网格首行左对齐修复（2026-12-01）

## 问题

图库少于一行时，第一行缩略图会被水平居中，而不是从内容区左缘开始。用户报告 4 项资料库的
第一张卡片出现在内容区中间偏右；此时滚动列表缩略图、查看器等其它入口仍然从左侧开始，
扫描顺序前后不一致。

## 根因

`ImageGallery/Scenes/MainWindow/PhotosStyle/Grid/NativePhotoGridLayout.swift` 的
`rowOriginX(row:columns:)`（第 284–296 行）在**首行之外**返回 `sectionInset.left`，但首行
未填满时改为按剩余宽度居中：

```swift
guard row == 0, preparedItemCount > 0, preparedItemCount < columns else {
    return sectionInset.left
}
let contentWidth = max(0, preparedViewportSize.width - sectionInset.left - sectionInset.right)
let groupWidth = CGFloat(preparedItemCount) * itemSize.width
    + CGFloat(max(0, preparedItemCount - 1)) * minimumInteritemSpacing
return sectionInset.left + max(0, (contentWidth - groupWidth) / 2)
```

该逻辑来自 commit `4c38e549`（2026-08-13，Consolidate library architecture and native
workflows），并非近期改造引入；它把“收藏集很小、不要贴着左缘孤零零”当作视觉优化，
但违背了图库从左到右、从上到下的固定扫描顺序。4 项、6 列时偏移量恰好等于一个列步长
（192 pt），所以看起来像“从第二列开始”。

## 修复

- `NativePhotoGridLayout.swift`：删除 `rowOriginX(row:columns:)`（及其 4 行注释），
  `layoutAttributesForItem(at:)` 的 x 坐标直接使用 `sectionInset.left`。
- `ImageGalleryTests/UI/Grid/NativePhotoGridInteractionPolicyTests.swift`：
  `sparseFirstRowIsCenteredWithoutChangingItsColumnPolicy` 更名为
  `sparseFirstRowStaysLeadingAlignedWithoutChangingItsColumnPolicy`；断言从“首行居中”
  改为“首项 minX == 16、次项间距 == 8”，并保留列数策略断言。

## 验证

| 项目 | 结果 |
| --- | --- |
| 定向网格布局单测 | `NativePhotoGridInteractionPolicyTests` + `NativePhotoGridColumnPolicyTests` 41 tests 全过 |
| 全量单测 | 1189 tests / 143 suites，仅 2 个既有失败（另一 agent 的缩略图尺寸 WIP：`ContentViewModelInitTests.swift:75`、`SettingsMigrationPolicyTests.swift:23`） |
| 静态分析 | `python3 scripts/run-static-analysis.py` PASS |
| 发布门禁 | `ruby scripts/release-gate.rb` All 11 release gates PASS |
| 契约测试 | `python3 -m unittest discover -s scripts/tests -p 'test_*.py'` OK |
| 文档链接 | `python3 scripts/check-docs-links.py --quiet` OK |
| 真机 | 隔离库 4 项（jpg + PDF + docx + md），修复前首项起点 901 px、修复后 518 px；同一构建谱系，仅差本次改动 |

真机测量（窗口 1400×860 pt，截图 2800×1720 px，内容区左缘 444 px = 222 pt）：

- 修复前：文档缩略图左缘 1298 / 1681 / 2064 px；首项照片内容左缘 901 px。
- 修复后：文档缩略图左缘 914 / 1298 / 1681 px；首项照片内容左缘 518 px。
- 整体左移 384 px（= 192 pt = 一个列步长），首格左缘落在 16 pt 内容内边距处。

截图：`01-before-centered-first-row.jpg`、`02-after-leading-aligned-first-row.jpg`
（仅含合成样例文档与图库样例照片，无用户数据）。

## 限制与后续

- 本修复只改变首行起始位置；列数策略、列间距、末行左对齐行为未变。
- 已有用户若已拖动过缩略图尺寸，列数不同会让“原先居中偏移几个列步长”不同，修复后统一回到左缘。