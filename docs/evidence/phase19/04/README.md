# 04 · 沉浸查看

[交互试用与同图对照](index.html) · [素材来源与授权](../01/README.md) · [设计系统](../../../design/design-system.md)

2026-12-13 · NP-1906 第 1 批。沿用六张照片，按文件名升序打开第二张 chelsea.png。应用截图为 2×，样稿为 1×。在对照页切换明暗与宽窄，进入交互试用后可用方向键切图，＋／− 放缩，0 恢复适应，Esc 返回。双击缩略图或聚焦后按回车重新进入。

| 窗口 | 应用适应 | 应用放大 | 应用返回 | 暖灰候选 | 中性灰对照 | 提示避让 | 隐退 |
|---|---|---|---|---|---|---|---|
| 1440 × 900 浅色 | [适应](04-light-fit.png) | [125%](04-light-zoom.png) | [图库](04-light-return.png) | [暖灰](04-light-target.png) | [中性灰](04-light-neutral.png) | [125%](04-light-feedback.png) | [静置](04-light-quiet.png) |
| 1440 × 900 深色 | [适应](04-dark-fit.png) | [125%](04-dark-zoom.png) | [图库](04-dark-return.png) | [暖灰](04-dark-target.png) | [中性灰](04-dark-neutral.png) | [125%](04-dark-feedback.png) | [静置](04-dark-quiet.png) |
| 690 × 500 浅色 | [适应](04-narrow-light-fit.png) | [125%](04-narrow-light-zoom.png) | [图库](04-narrow-light-return.png) | [暖灰](04-narrow-light-target.png) | [中性灰](04-narrow-light-neutral.png) | [125%](04-narrow-light-feedback.png) | [静置](04-narrow-light-quiet.png) |
| 690 × 500 深色 | [适应](04-narrow-dark-fit.png) | [125%](04-narrow-dark-zoom.png) | [图库](04-narrow-dark-return.png) | [暖灰](04-narrow-dark-target.png) | [中性灰](04-narrow-dark-neutral.png) | [125%](04-narrow-dark-feedback.png) | [静置](04-narrow-dark-quiet.png) |

## 候选取舍

- **明度与色偏**　浅色从图库的 #F2F1EE 降到 #E7E5E1，深色用 #272523。中性灰用 #E5E5E5 和 #252525，近似等明度。暖灰与图库过渡更连贯，浅色高光边缘仍清楚。中性灰更适合检查背景色偏，保留在评审页。此处仅比较视觉感受，不作校色结论。
- **作品中心**　宽窗应用截图里，侧栏与顶部区域使作品中心约在 (815, 477)。样稿暂时隐藏导航，围绕窗口中心 (720, 450) 排列。窄窗中心为 (345, 250)。首版将小图放大到铺满可用高度，细节变软。改为按实测的 451 × 300 展示这张照片，较大作品等比缩小。缩放百分比相对适应尺寸计算。
- **提示与避让**　窄窗应用首次放大时，125% 提示与下边缘重叠。候选将切图按钮移到标题两侧，上下等量留出宽窗 54、窄窗 42 点。底部提示持续 1.2 秒，顶部保留倍率和复位入口。每步乘除 1.25，最大 8 倍，超出画布后可拖动。代价是大图可用高度减少。
- **隐退与焦点**　静置 2.2 秒后隐去工具栏，移动指针或键盘输入恢复。工具栏悬停、键盘聚焦和拖动期间保留控件。隐退只改变透明度，画布不重排。减少动态效果时取消渐变和位移动画。
- **返回**　图库保留原有节点和缩放档位。进出时用 240 ms 连接缩略图与作品，切图后返回当前素材，焦点跟随。仅当目标已离开视口时滚动到最近可见位置。候选只模拟照片浏览，未移除正式应用的分享、详情等命令，也未更改用户偏好。

## 验证记录

- 隔离工程 ig1904 的 7 项 UI 测试全部通过。四组摄影窗口从首次放大返回后，窗口尺寸及第二张缩略图的坐标、宽高与进入前一致。另有首档提示与详情、双击转场端点、回车转场测试。
- 浏览器四组检查覆盖六张图的中心与边界、背景切换、提示时限、焦点保留、拖动边界、五档图库滚动恢复和连续输入中断。深色用例模拟减少动态效果。另复跑 02 和 03 共八组检查，全部通过。
- 自动化使用虚拟时间、模拟拖动并主动结束转场来检查端点。真实应用的测试验证现状，样稿尚未接入生产。隐退时长、切换流畅度和不同尺寸原片仍需接入后录屏复验。

## 复跑

从仓库根目录运行。渲染和交互检查使用本机 Chrome。

```bash
work=$(mktemp -d)
study=docs/evidence/phase19/04
python3 "$study/capture.py" "$work/app"
(cd "$work/app" && xcodebuild test -project ImageGallery.xcodeproj -scheme ImageGallery \
  -destination platform=macOS -parallel-testing-enabled NO -derivedDataPath "$work/dd" \
  -resultBundlePath "$work/run.xcresult" -only-testing:ImageGalleryUITests/DesignWideLightTest \
  -only-testing:ImageGalleryUITests/DesignWideDarkTest -only-testing:ImageGalleryUITests/DesignNarrowLightTest \
  -only-testing:ImageGalleryUITests/DesignNarrowDarkTest \
  -only-testing:ImageGalleryUITests/SharedTransitionUITest \
  -only-testing:ImageGalleryUITests/ImmersiveViewTest/test_firstZoomStepShowsFeedbackAndInspectorKeepsViewerAvailable) &&
xcrun xcresulttool export attachments --path "$work/run.xcresult" --output-path "$work/windows" &&
python3 "$study/export.py" "$work/windows"
python3 "$study/render.py"
python3 "$study/check.py"
```
