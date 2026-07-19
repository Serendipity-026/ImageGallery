import SwiftUI

struct NativePhotosToolbarViewModeMenu: View {
    @Binding var viewMode: ViewMode

    var body: some View {
        Menu {
            ForEach(ViewMode.allCases) { mode in
                Button {
                    viewMode = mode
                } label: {
                    if mode == viewMode {
                        Label(mode.label, systemImage: "checkmark")
                    } else {
                        Text(mode.label)
                    }
                }
            }
        } label: {
            Label(viewMode.label, systemImage: viewMode.toolbarSymbolName)
                .photosToolbarSymbol(opticalScale: viewMode.toolbarOpticalScale)
        }
        .photosToolbarMenuControl()
        .accessibilityIdentifier("libraryToolbarViewMode")
        .help(Copy.viewModeHelp(viewMode.label))
    }
}

private extension ViewMode {
    var toolbarSymbolName: String {
        switch self {
        case .grid:
            "square.grid.2x2"
        case .list:
            "list.bullet"
        case .timeline:
            "chart.bar.doc.horizontal"
        @unknown default:
            "square.grid.2x2"
        }
    }

    var toolbarOpticalScale: CGFloat {
        switch self {
        case .grid, .timeline:
            ToolbarIconStyle.OpticalScale.dense
        case .list:
            ToolbarIconStyle.OpticalScale.standard
        @unknown default:
            ToolbarIconStyle.OpticalScale.dense
        }
    }
}
