//
//  ImmersivePhotoView+ChromeStyle.swift
//  ImageGallery
//
//  Immersive chrome 按钮通用样式 (ChromeIconButtonStyle)
//  V6.96.37.3: 从 ImmersivePhotoView.swift 抽出 — 让主 file 收敛到 chrome + body 调度
//    - 33 行 ChromeIconButtonStyle struct (注释 9 + struct 24)
//
//  V6.95.1 part 6 follow-up-11: chrome 按钮通用样式 — Photos 实际风格
//    idle 时无背景, hover 时半透明白圈出现 (0.12 opacity), 按下时 0.20 opacity
//  V6.95.4 (visual V-2.4): immersive chrome button 升级 — 加 hover 反馈
//    之前 ChromeIconButtonStyle 只有 pressed (0.92 scale + 0.20 opacity) 反馈
//    缺 hover: 鼠标进入 chrome button 视觉无变化
//    3 档: resting 0.12 / hover 0.16 / pressed 0.20
//    scale 跟 pressed 同步 (0.92) — hover 不缩, 保持 chrome 视觉稳定
//
//  抽出后 — chrome 样式完全独立, 未来加 disabled 态变体时范式清楚
//

import SwiftUI


// V6.95.1 part 6 follow-up-11: chrome 按钮通用样式
//   macOS Photos 实际风格: idle 时无背景, hover 时半透明白圈出现 (0.12 opacity), 按下时 0.20 opacity
//   配合 button disabled 态自动透明 — 跟 systemButton 视觉一致
// V6.95.4 (visual V-2.4): immersive chrome button 升级 — 加 hover 反馈
//   之前 ChromeIconButtonStyle 只有 pressed (0.92 scale + 0.20 opacity) 反馈
//   缺 hover: 鼠标进入 chrome button 视觉无变化
//   Photos 真版行为: hover 时 background 0.12 → 0.16 (微亮), pressed 时 → 0.20
//   3 档: resting 0.12 / hover 0.16 / pressed 0.20
//   scale 跟 pressed 同步 (0.92) — hover 不缩, 保持 chrome 视觉稳定
struct ChromeIconButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        let bgOpacity: Double = configuration.isPressed ? 0.20 : (isHovered ? 0.16 : 0.12)
        return configuration.label
            .background(
                Circle()
                    .fill(Color.white.opacity(bgOpacity))
                    .opacity(isEnabled ? 1 : 0.3)
                    .animation(Animations.quick, value: configuration.isPressed)
                    .animation(Animations.standard, value: isHovered)
            )
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .animation(Animations.quick, value: configuration.isPressed)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}


