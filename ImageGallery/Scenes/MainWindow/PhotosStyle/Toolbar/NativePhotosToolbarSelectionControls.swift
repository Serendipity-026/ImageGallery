import SwiftUI

struct NativePhotosToolbarSelectionControls: View {
    let actions: NativePhotosToolbarActions
    let isEnabled: Bool
    let isInDuplicatesMode: Bool

    private var unavailableHelp: String { "请先选择一张或多张照片" }

    var body: some View {
        ControlGroup {
            Button(action: actions.favoriteSelection) {
                Label(Copy.toolbarFavoriteLabel, systemImage: "heart")
            }
            .help(isEnabled ? Copy.toolbarFavoriteHelp : unavailableHelp)

            Menu {
                ForEach(1...5, id: \.self) { rating in
                    Button(action: { actions.setSelectionRating(rating) }) {
                        Label("评为 \(rating) 星", systemImage: "star.fill")
                    }
                }
                Divider()
                Button(Copy.clearRating, action: { actions.setSelectionRating(0) })
            } label: {
                Label("评分", systemImage: "star")
            }
            .help(isEnabled ? Copy.toolbarRatingHelp : unavailableHelp)

            Button(action: actions.shareSelection) {
                Label(Copy.toolbarShareLabel, systemImage: "square.and.arrow.up")
            }
            .help(isEnabled ? Copy.toolbarShareHelp : unavailableHelp)

            Menu {
                Button(action: actions.rotateSelectionLeft) {
                    Label("向左旋转", systemImage: "rotate.left")
                }
                Button(action: actions.rotateSelectionRight) {
                    Label("向右旋转", systemImage: "rotate.right")
                }
                Divider()
                Button(action: actions.revealSelectionInFinder) {
                    Label("在 Finder 中显示", systemImage: "folder")
                }
                Button(action: actions.markupSelection) {
                    Label("标注", systemImage: "pencil.tip.crop.circle")
                }
                Divider()
                Button(action: actions.mergeDuplicates) {
                    Label(Copy.toolbarMergeDuplicates, systemImage: "checkmark.circle")
                }
                .disabled(!isInDuplicatesMode)
            } label: {
                Label(Copy.toolbarMoreLabel, systemImage: "ellipsis.circle")
            }
            .help(isEnabled ? Copy.toolbarMoreHelp : unavailableHelp)

            Button(role: .destructive, action: actions.deleteSelection) {
                Label("移到回收站", systemImage: "trash")
            }
            .help(isEnabled ? "将选中的照片移到回收站" : unavailableHelp)
        }
        .labelStyle(.iconOnly)
        .controlSize(.regular)
        .symbolRenderingMode(ToolbarIconStyle.renderingMode)
        .font(.system(size: ToolbarIconStyle.size, weight: ToolbarIconStyle.weight))
        .tint(.primary)
        .disabled(!isEnabled)
    }
}
