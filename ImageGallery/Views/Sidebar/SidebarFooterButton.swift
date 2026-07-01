//
//  SidebarFooterButton.swift
//  ImageGallery
//
//  V6.115 (R-15b follow-up): 从 SidebarView.swift 抽 SidebarFooterButton 独立 file
//   抽完后 SidebarView.swift 781 → 695 行, sub-struct 集中到 Views/Sidebar/
//   (跟 R-1 Views/ 子目录化 + R-15a DetailView sub-struct 抽同 pattern, 0 业务逻辑改动)
//   SidebarFooterButton 已是 internal struct (SidebarView.swift 主体是 internal), 0 access control 改动
//
//  (V6.95.4 + V6.95.8 sub-struct 原 commit 注释保留)
//

// V6.153: 加 `import SwiftUI` 修 V6.115 R-15b 抽 file 漏 import
//   跟 V6.150 MainSplitView / V6.150 TagChip / V6.150 ContentView+Sheets 同 pattern (抽 file 漏 cross-file 依赖)

import SwiftUI

struct SidebarFooterButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            label()
                .font(Typography.sidebarCount)
                .foregroundStyle(isHovered ? Color.accentColor : .secondary)
                .opacity(isHovered ? 1.0 : 0.85)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .background(
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(Color.accentColor.opacity(isHovered ? 0.08 : 0.0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(Animations.toolbarHover, value: isHovered)
    }
}

#Preview {
    // P4.1.1: model parameter 加进 init 后, Preview 用 suite 隔离 UserDefaults
    //   suite 独立, 不污染 standard 也不持久化
    let previewDefaults = UserDefaults(suiteName: "com.iridescent.ImageGallery.preview") ?? .standard
    SidebarView(
        selection: .constant(.all),
        photoSelection: .constant(SelectionState()),
        thumbnailSize: .constant(170),
        sortOption: .constant(.importedAtDesc),
        model: ContentViewModel(settings: UserSettings(defaults: previewDefaults))
    )
    .frame(width: SheetMetrics.sidebarPreviewWidth, height: SheetMetrics.sidebarPreviewHeight)
}
