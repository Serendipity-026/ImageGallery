//
//  BoxSelectionOverlay.swift
//  ImageGallery
//
//  V3.7.1: ⌥+drag 框选视觉层
//  之前 BoxSelectionGesture 没视觉反馈, 用户不知道框选生效
//  加 2pt accent border + 半透明 accent 填充
//  范式: macOS Photos / Finder 文件框选一致
//
//  V6.22.9: 砍"已选 N 张" floating label
//   - 之前 drag 期间显示 "已选 N 张" 让用户误以为**实时**选中
//     (cell.selectedIDs 在 drag 时不变, 只 onEnded 才设置 — 跟 Photos.app 一致)
//   - 但 "已选 N 张" 视觉强暗示 cell 已经被选中, 用户期望框完才选 (实际行为)
//   - 删 label: drag 期间只显示 rect, 无数字误导
//   - 选区反馈在 onEnded 之后: detail panel / toolbar 显示
//
//  V6.22.9: 改用 ZStack(alignment: .topLeading) + .offset(x: rect.minX, y: rect.minY)
//   - 之前用 .position(x: rect.midX, y: rect.midY) 视觉滞后 1-2pt (用户反馈 'marquee 不跟鼠标')
//   - offset 从 ZStack origin (即 photoGrid 命名空间的 (0,0)) 平移 rect,
//     跟 drag.value.location 在同一坐标空间, 像素级对齐
//

import SwiftUI

struct BoxSelectionOverlay: View {
    let rect: CGRect
    // V6.95.50 (P0-A): inRectCellFrames — 框范围内 cell 列表, 实时高亮
    //   Photos 范式: drag 期间 cell 视觉变色 (跟最终选中态一致), 让用户清楚"哪些会被选"
    let inRectCellFrames: [CellFrame]
    // V6.95.50 (P0-B): cursorPoint — 当前 cursor 位置, badge 跟随
    //   Photos 范式: floating badge 在 cursor 附近 (cursor 右下 10pt), 不是固定框右上
    let cursorPoint: CGPoint?
    // V6.95.3 (visual V-1.1): colorScheme 注入 — 暗色下选区走 Surface.selectedDark (0.22)
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // V6.95.50 (P0-A + P0-B): box select 跟 Photos 真版对齐
        //   P0-A: drag 期间 cell 实时高亮 (in-rect cell accent 0.18 fill, 跟 cell selected 视觉一致)
        //         之前 V6.22.9 砍 "已选 N 张" label 是因为 drag 期间 cell 不变色 → 视觉误导
        //         现在 cell 实时变色, label 文案改 "已选 N 张" 不再误导
        //   P0-B: floating badge 跟 cursor (cursor 右下 10pt), 不是固定框右上
        //         Photos 真版: badge 在 mouse 附近, 视觉锤"框在动, 数字也跟着"
        //   4 角 dot handles + 0.10 accent fill + 2pt stroke 保持
        // 2026-07-08: overlay 用整块 photoGrid 坐标系 top-leading 绘制。
        //   之前把整个 ZStack position 到 rect.midX/midY, 同时子元素再 offset,
        //   SwiftUI 会把 badge/cell offset 纳入 ZStack 布局尺寸, 导致主框像固定浅蓝方块一样跟鼠标漂移。
        //   现在所有元素直接以 photoGrid 坐标定位, marquee rect 从 drag 起点稳定拉伸。
        GeometryReader { _ in
            ZStack(alignment: .topLeading) {
            // 主框 — accent fill 0.18 (P0-A 升级从 0.10 → 0.18 让 fill 更明显, 之前 0.10 在某些壁纸背景下看不太到)
            // + 2pt stroke 描边
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.accentColor.opacity(0.18))
                .frame(width: rect.width, height: rect.height)
                .overlay(
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                )
                .offset(x: rect.minX, y: rect.minY)

            // in-rect cell 高亮 — 跟主框同色 0.18 (跟 cell selected 视觉一致)
            ForEach(inRectCellFrames, id: \.id) { cell in
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.18))
                    .frame(width: cell.frame.width, height: cell.frame.height)
                    .offset(x: cell.frame.minX, y: cell.frame.minY)
            }

            // 4 角 dot handles — photoGrid 坐标 (左上/右上/左下/右下)
            ForEach(0..<4) { idx in
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 6, height: 6)
                    .offset(
                        x: rect.minX + CGFloat(idx % 2) * rect.width - 3,
                        y: rect.minY + CGFloat(idx / 2) * rect.height - 3
                    )
            }

            // floating badge — 跟 cursor, 相对容器 origin 偏移
            if let cursor = cursorPoint {
                HStack(spacing: 4) {
                    Text(Copy.marqueeCountLabel)
                    Text("\(inRectCellFrames.count)")
                        .monospacedDigit()
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .padding(.horizontal, Spacing.xsPlus)
                .padding(.vertical, 4)
                .background(Capsule().fill(.regularMaterial))
                .overlay(Capsule().strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 0.5))
                .shadow(color: Color.black.opacity(0.18), radius: 6, y: 2)
                .offset(x: cursor.x + 12, y: cursor.y - 32)
            }
        }
        }
        .allowsHitTesting(false)
    }
}
