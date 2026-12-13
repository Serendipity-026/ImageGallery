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
        // The visible toolbar label is intentionally icon-only. Make the
        // control's semantic name stable and expose the active presentation
        // as its value, rather than letting AppKit retain the first Label's
        // text after a mode change.
        .accessibilityLabel(Copy.toolbarViewModeHelp)
        .accessibilityValue(viewMode.label)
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
        @unknown default:
            "square.grid.2x2"
        }
    }

    var toolbarOpticalScale: CGFloat {
        switch self {
        case .grid:
            ToolbarIconStyle.OpticalScale.dense
        case .list:
            ToolbarIconStyle.OpticalScale.standard
        @unknown default:
            ToolbarIconStyle.OpticalScale.dense
        }
    }
}
