# 主图库摄影样稿 · 01

[滑动对照](compare.html) · [上一轮布局](../README.md) · [设计系统](../../../design/design-system.md)

## 样本与复验范围

同一组 6 张照片按文件名升序排列，选中第 2 张 chelsea.png。隔离图库不带评分和色标，保留空控件。浅深外观分别对照 1440 × 900 与 690 × 500。应用侧是 Xcode 窗口附件，2×。候选侧是 1× Chrome 渲染，逻辑尺寸相同。对照页按窗口宽度对齐，浏览器字体与原生控件的像素差异不作为缺陷。

| 窗口 | 应用基线 | 目标样稿 |
|---|---|---|
| 宽窗浅色 | [应用](01-light-before.png) | [候选](01-light-target.png) |
| 宽窗深色 | [应用](01-dark-before.png) | [候选](01-dark-target.png) |
| 窄窗浅色 | [应用](01-narrow-light-before.png) | [候选](01-narrow-light-target.png) |
| 窄窗深色 | [应用](01-narrow-dark-before.png) | [候选](01-narrow-dark-target.png) |

## 设计取舍

- 保留原图比例、暖灰与暖棕语义、常驻评分和色标。以深蓝发射场检查暗部边缘，候选增加细内边线，选中外框与作品间留 2 点。选中名称限定在图像底部，避免覆盖主体。深色纹理图仍需在真实显示器上判断内边线是否过亮。
- 暂不采用固定 175 点图像高度。窄窗中横幅与竖幅占用比例发生变化，候选容纳更多评分信息，竖图也明显变小。继续保留应用的列宽算法和用户间距，后续用双面板与五档缩放验证。
- 选中导航文字与实底候选对比度为浅色 4.82、深色 5.48。选中框与画布为 5.91、5.63。按 sRGB 相对亮度计算，未覆盖照片上渐变文字和系统增强对比度。
- 浏览器样稿仅模拟选择、侧栏、明暗和密度。工具栏图标为位置示意，折叠入口、删除、消息、详情与搜索的实际可达性仍归工作区批次。未修改生产样式。

## 结果与待复现问题

2026-12-13，基于 b6f2d9cc 应用源码。首次同进程重启时未找到主窗口，后改为各用例独立启动。按元素序号选择曾选到第三张，改为按文件名选取。最终 ig19photo4 四项通过。浏览器两种外观、两种宽度、五档共 20 组检查通过，覆盖六张图解码、选中项、评分区与图像不重叠、网格无水平溢出。宽窗五档每行可见样本数为 6、6、6、5、4，窄窗为 4、3、2、2、1。

**待复现**　连续先跑窄窗再跑宽窗时，首个宽窗的单元宽度曾为 598.5 点，等待 15 秒仍未达到预期，下一次宽窗启动则约 199.7 点。两张宽窗基线均经过放大一档再缩回，滑杆值恢复且单元宽度小于 260 点。该操作仅用于统一拍摄条件。后续在未插入采集代码的应用中交叉明暗顺序，验证窗口恢复与列数计算时机，尚不能归因于主题。

## 素材来源

- [NASA 阿波罗 11 号发射](https://commons.wikimedia.org/wiki/File:Apollo_11_Launch_-_GPN-2000-000630.jpg)使用 Wikimedia Commons 的 500 像素版本，美国公有领域，文件名 apollo.jpg。
- 其他五张来自 [scikit-image v0.22.0](https://github.com/scikit-image/scikit-image/tree/v0.22.0/skimage/data)。按[数据说明](https://scikit-image.org/docs/stable/api/skimage.data.html)，chelsea.png 由 Stefan van der Walt 提供，coffee.png 由 Rachel Michetti 提供，grass.png 源自 DeviantArt，gravel.png 源自 CC0Textures，四张均为 CC0。rocket.jpg 为 SpaceX 发布的公有领域发射照片。仅用于内部设计比较。

## 重跑

在 Git 根执行。需要 macOS 桌面、Xcode 和 Chrome。只在新建临时副本中添加本地素材、固定测试窗口尺寸与测试类。保留原有 UI 测试隔离校验。导入脚本会替换四份同名基线，先核对窗口内容。

```bash
work=$(mktemp -d)
study=docs/evidence/phase19/01
python3 "$study/capture.py" "$work/app"
(cd "$work/app" && xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO -derivedDataPath "$work/dd" \
  -resultBundlePath "$work/run.xcresult" -only-testing:ImageGalleryUITests/DesignWideLightTest \
  -only-testing:ImageGalleryUITests/DesignWideDarkTest -only-testing:ImageGalleryUITests/DesignNarrowLightTest \
  -only-testing:ImageGalleryUITests/DesignNarrowDarkTest) &&
xcrun xcresulttool export attachments --path "$work/run.xcresult" --output-path "$work/windows" &&
python3 "$study/import_baselines.py" "$work/windows"
python3 "$study/render.py"
python3 "$study/check_layout.py"
```
