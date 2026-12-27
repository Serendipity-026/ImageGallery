# DS-08.2 · 密度实验

[等比例对照三档实窗](index.html) · [原始测量](measurements.txt) · [工作流基线](../DS-08.1/README.md)

在 690 × 500 pt 窗口，紧凑档让尺寸和比例进入首屏，宽松档让日期来源移出首屏。两种窗口下，缩小间距都没有增加完整可见的素材数。正式应用未新增密度选项，场景取舍留给 DS-08.3。

## 首屏实测

| 记录项 | 紧凑 | 标准 | 宽松 |
|---|---:|---:|---:|
| 图库与侧栏间距 / 详情组内行距（pt） | 2 / 4 | 4 / 8 | 8 / 12 |
| 窄窗素材，完整 / 部分 | 2 / 2 | 2 / 2 | 2 / 2 |
| 窄窗侧栏，完整 / 部分 | 10 / 1 | 10 / 1 | 9 / 0 |
| 窄窗完整属性 | 10 | 8 | 7 |
| 窄窗日期来源底边至视口底部（pt） | 40 | 8 | −24 |
| 宽窗素材，完整 / 部分 | 18 / 6 | 18 / 6 | 18 / 6 |
| 宽窗侧栏，完整 / 部分 | 12 / 0 | 12 / 0 | 12 / 0 |
| 宽窗完整属性 | 13 | 13 | 13 |

图库固定缩放档位后，单元格宽度随可用空间调整。宽窗 1470 × 923 pt 维持 6 列，窄窗维持 2 列。宽松档在窄窗中还会把侧栏的「重复项」推到首屏下方。三档在窄窗中都需要滚动一次才能到达文件夹。

## 可读性与命中

- 窄窗截图中，三档均能读完整个样本文件名。紧凑档的比例值贴近窗口底边，标准档能读完日期和来源，宽松档只露出日期上沿。紧凑档侧栏的「最近删除」文字可读，但按钮底部超出视口，仍按部分露出计。
- 详情面板均宽 320 pt。色标在宽窗占一行，在窄窗占两行。三档文件名按钮都为 114.5 × 15 pt。日期含来源才计入，负值表示来源底边超出视口。展示页的三档样稿在浅色和深色窄版均高 227、255、283 pt。
- 六组详情的 5 颗星和 8 个色标均至少 24 × 24 pt，未测到边框重叠。侧栏完整导航按钮高至少 28 pt，边框无交集。点击蓝色后核对绿色未选中，评分保持三星。
- 图库首张素材的 4 对相邻星级辅助功能边框均有交集，最大水平交集 2 pt，第三、四星中心相距 18.25 pt。六组分别在图库中心分界线两侧各 2 pt、详情相邻星级边缘向内 2 pt 点击，均依次得到四星、三星。该结果仅覆盖采样点，未验证分界线本身或所有相邻控件的实际误点率。
- 每组都提交备注、重开详情、返回图库并核对选中位置和整理结果，再从图库修改评分与色标。

## 截图索引

| 实窗 | 紧凑 | 标准 | 宽松 |
|---|---|---|---|
| 窄窗图库 | [紧凑](narrow-compact-grid.png) | [标准](narrow-standard-grid.png) | [宽松](narrow-relaxed-grid.png) |
| 窄窗详情 | [紧凑](narrow-compact-details.png) | [标准](narrow-standard-details.png) | [宽松](narrow-relaxed-details.png) |
| 窄窗备注重开 | [紧凑](narrow-compact-edited.png) | [标准](narrow-standard-edited.png) | [宽松](narrow-relaxed-edited.png) |
| 窄窗文件位置 | [紧凑](narrow-compact-location.png) | [标准](narrow-standard-location.png) | [宽松](narrow-relaxed-location.png) |
| 窄窗返回图库 | [紧凑](narrow-compact-returned.png) | [标准](narrow-standard-returned.png) | [宽松](narrow-relaxed-returned.png) |
| 宽窗图库 | [紧凑](wide-compact-grid.png) | [标准](wide-standard-grid.png) | [宽松](wide-relaxed-grid.png) |
| 宽窗详情 | [紧凑](wide-compact-details.png) | [标准](wide-standard-details.png) | [宽松](wide-relaxed-details.png) |
| 宽窗备注重开 | [紧凑](wide-compact-edited.png) | [标准](wide-standard-edited.png) | [宽松](wide-relaxed-edited.png) |
| 宽窗返回图库 | [紧凑](wide-compact-returned.png) | [标准](wide-standard-returned.png) | [宽松](wide-relaxed-returned.png) |

## 复测

2026-12-24，macOS 简体中文深色主窗口。[实窗用例](../../../../../ImageGalleryUITests/Regression/WorkflowBaselineUITest.swift)沿用基线的 60 张同图 PNG 和属性联合矩形计数。仅 Debug UI 测试进程读取 `-uitest-density-sample`，标准档沿用现有设置，其他两档只覆盖布局输入。未覆盖长文件名、多语言、带 EXIF 的素材或不同缩放偏好。

```sh
xcodebuild test -scheme ImageGallery -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ImageGalleryUITests/NarrowCompactDensityUITest \
  -only-testing:ImageGalleryUITests/NarrowStandardDensityUITest \
  -only-testing:ImageGalleryUITests/NarrowRelaxedDensityUITest \
  -only-testing:ImageGalleryUITests/WideCompactDensityUITest \
  -only-testing:ImageGalleryUITests/WideStandardDensityUITest \
  -only-testing:ImageGalleryUITests/WideRelaxedDensityUITest \
  -only-testing:ImageGalleryUITests/DesignGalleryUITest/test_densitySamplesKeepCommonWidth
```
