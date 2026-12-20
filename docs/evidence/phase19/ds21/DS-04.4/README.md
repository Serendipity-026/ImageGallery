# DS-04.4 · 连续调节

2026-12-20 · [主计划](../../../../plans/master-plan.md#ds21) · [设计规范](../../../../design/design-system.md)

基于 7aad40e8，macOS 27.3，简体中文，隔离图库。以下是 12 月 19 日末轮深色模式截图，数值和操作结果来自同轮实窗断言。

| 场景 | 步进与端点 | 验收结果 |
|---|---|---|
| [图库缩放](slider-library.png) | 1 pt，110–240 pt | 指针点击中点吸附至 175 pt，按右方向键步进至 176 pt。Home、End 后继续越界按键保持端点，对应减号或加号禁用 |
| [查看器缩放](slider-viewer.png) | 5 个百分点，100%–800% | Home 后按右方向键得到 105%，End 后放大按钮禁用。键盘焦点包围缩放组 |
| [查看设置](slider-settings.png) | 1 pt，间距 2–16 pt，圆角 0–16 pt | 实际拖动间距到 16 pt，左方向键回到 15 pt。圆角按 Home 到 0 pt。两条滑块等高且左端对齐 |
| [视频进度](slider-position.png) | 1 秒，当前可定位区间 | 点击轨道后按左方向键核对时间码，Home 回到片头。另测播放中定位、暂停定位和音视频方向键不切换素材 |
| [音频音量](slider-volume.png) | 5 个百分点，0%–100% | 左方向键降低 5 个百分点，Home、End 到达两端，静音与取消静音仍可用 |

## 回归与边界

[共享滑块](../../../../../ImageGallery/UI/Components/ContinuousSlider.swift)保留 AppKit 的指针跟踪和可调节语义。[缩放适配](../../../../../ImageGallery/UI/Components/ChromeSlider.swift)仅在指针操作时量化数值。图库外层在滑块持有焦点时让出方向键，避免选择素材或把键盘微调吸回预设。

[组件测试](../../../../../ImageGalleryTests/UI/ContinuousSliderTests.swift)覆盖 2–2.75 秒的非零起点短区间、重复触及边界不重复提交、禁用后拒绝调整、音量连续 20 次增减精确到达两端，以及减少动态效果时按压尺寸不变。未实听 VoiceOver，浅色和增强对比度未单独截图。

Release 严格构建通过。Debug 下 Swift Testing 1313 项（含 1 项 Time Machine 条件跳过）、XCTest 21 项、实窗测试 16 项，零失败。
