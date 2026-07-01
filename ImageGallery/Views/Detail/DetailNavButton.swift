//
//  DetailNavButton.swift
//  ImageGallery
//
//  V6.117 (R-7 follow-up): 从 DetailView.swift 抽 DetailNavButton 独立 file
//   抽完后 DetailView.swift 642 → 588 行, helper 集中到 Views/Detail/ 利于 preview + 测试
//   跟 R-15a 抽 RatingStarsView/TagChip/FlowLayout 同 pattern, 0 业务逻辑改动
//   access control: private func detailNavButton -> internal struct DetailNavButton
//   (默认, 跨 file 可见, caller 改成 DetailNavButton(systemName:help:action:))
//

import SwiftUI

/// 详情导航按钮（← / →）
struct DetailNavButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    init(systemName: String, help: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.help = help
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(Typography.detailLabel)
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                // V4.21.0: 撤回 .glassEffect——macOS 26 单 view 视觉副作用
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
