# 02 · 图库与详情

[查看对照与交互样稿](index.html) · [主图库与素材授权](../01/README.md) · [设计系统](../../../design/design-system.md)

## 当前路径与候选方案

应用的单选详情位于查看器内，多选时使用图库批量面板。单选回归路径为图库双击 → 查看器打开详情 → Esc 关闭详情 → 返回图库。样稿探索保留图库并排编辑的方案。它尚未接入正式应用，也不改变多选或查看器的命令。

保持 01 的六张照片，按文件名升序，选中第二张 chelsea.png。应用附件按 2× 采集，目标图按 1× 渲染。宽窗为 1440 × 900，窄窗为 690 × 500。测试副本仅显示隔离图库示例路径，避免暴露本机账户。两种路径的画布不同，比较时以素材身份、信息顺序与返回位置为准。

| 环境 | 查看器详情 | 返回图库 | 并排候选 |
|---|---|---|---|
| 宽窗浅色 | [详情](02-light-open.png) | [返回](02-light-return.png) | [样稿](02-light-target.png) |
| 宽窗深色 | [详情](02-dark-open.png) | [返回](02-dark-return.png) | [样稿](02-dark-target.png) |
| 窄窗浅色 | [详情](02-narrow-light-open.png) | [返回](02-narrow-light-return.png) | [样稿](02-narrow-light-target.png) |
| 窄窗深色 | [详情](02-narrow-dark-open.png) | [返回](02-narrow-dark-return.png) | [样稿](02-narrow-dark-target.png) |

## 设计取舍

- 标题和关闭按钮固定。缩略图、文件名及格式尺寸组成摘要。重命名放在文件名旁，切换素材时重新绑定各编辑字段。
- 整理区先放评分和色标，随后是标签、相簿、素材日期和备注。日期来源紧随日期。应用中的七种色标与清除入口保留。点击当前星级再次清除评分。
- 文件属性使用无底色的键值行，只读标记只出现一次。文件名和尺寸提供复制按钮，文本也可选取。浏览器拒绝剪贴板权限时提示手动复制。应用内的路径、Finder、EXIF 等继续保留，此样稿未模拟所有扩展字段。
- 宽窗面板 320 点，侧边距 16 点，分组间距 20 点。窄窗面板 300 点，侧边距 12 点。窄窗打开时暂时收起导航，关闭时恢复用户之前的选择。预留滚动条空间，避免反复改变列数。
- 优先保留原列数，单元格小于 110 点时重新计算。面板开合时保持当前素材可见，未换图、未改变缩放或窗口宽度时还原原滚动位置。过渡为 160 毫秒，开启减少动态效果时直接切换。Esc 先退出字段，再关闭详情并将焦点交回工具栏。

样稿内的名称、标签、相簿、日期和备注只存在当前页面内存。相簿选项为演示数据，未提供文件写入、撤销、系统日期选择器兼容性或剪贴板实际写入的验收。页面重新加载会清空编辑。相同素材的评分、色标与网格同步。

## 复测方式

从仓库根运行。01 的生成器创建临时副本，02 扩展其测试，固定启动尺寸，沿用宽窗缩放往返校准，保留原 UI 测试隔离逻辑。确认窗口内容和路径处理后再导入截图。原始结果包保留图库、查看器、打开、关闭、返回五个时点，仓库只收录打开与返回。

```bash
work=$(mktemp -d)
study=docs/evidence/phase19/02
python3 "$study/capture.py" "$work/app"
(cd "$work/app" && xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO -derivedDataPath "$work/dd" \
  -resultBundlePath "$work/run.xcresult" -only-testing:ImageGalleryUITests/DesignWideLightTest \
  -only-testing:ImageGalleryUITests/DesignWideDarkTest -only-testing:ImageGalleryUITests/DesignNarrowLightTest \
  -only-testing:ImageGalleryUITests/DesignNarrowDarkTest) &&
xcrun xcresulttool export attachments --path "$work/run.xcresult" --output-path "$work/windows" &&
python3 "$study/export.py" "$work/windows"
python3 "$study/render.py"
python3 "$study/check.py"
```

## 验证记录

- 最初 ig1902 在两种窄窗下均由 690 点扩至 880 点，缩略图向右偏移 95 或 57.5 点。单独调整分栏最小宽度与折叠策略均未修复。降低整个窗口最小宽度虽能避免扩张，却会改变窗口约束，未采用。当前实现仅在从查看器返回时延后恢复图库组合最小宽度，保留 690 点下限。
- 浏览器通过 2 种宽度 × 2 种外观 × 5 档缩放。检查选中项、面板边界、关闭后缩略图位置及焦点、滚动恢复、备注隔离、评分色标回显与只读控件。深色用例强制开启减少动态效果。未进行逐帧录屏验收。
- ig1902final 的浅深宽窄四个独立摄影窗口全部通过。详情标题识别 chelsea.png，Esc 后查看器仍在，返回后窗口尺寸完全一致，缩略图的横纵坐标与宽高一致。窄窗保持 690 × 500，宽窗保持 1440 × 900。
- 项目开启 Swift 警告视为错误，41 项单元测试通过。首轮定向 UI 11 项通过，新增单图用例初次获取了无效坐标。复核窗口截图与层级后，改为在主窗口快照内按原始 ID 查找非空矩形，断言选中状态、位置及尺寸，单项复测通过，ig1902repeat 连续三次复测均通过。未做本阶段的全量发布验收。
