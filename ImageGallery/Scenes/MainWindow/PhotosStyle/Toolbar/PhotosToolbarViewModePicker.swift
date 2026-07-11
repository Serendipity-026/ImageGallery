import SwiftUI

struct PhotosToolbarViewModePicker: View {
    @Binding var viewMode: ViewMode

    var body: some View {
        Picker("显示方式", selection: $viewMode) {
            ForEach(ViewMode.allCases) { mode in
                Image(systemName: mode.icon).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 104)
        .controlSize(.small)
        .help("切换显示方式")
    }
}
