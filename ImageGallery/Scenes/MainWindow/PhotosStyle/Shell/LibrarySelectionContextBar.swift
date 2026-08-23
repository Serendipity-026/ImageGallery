import SwiftUI

/// A lightweight, in-context acknowledgement of the current library
/// selection. Toolbar actions remain stable in the window chrome; this bar
/// simply makes the active batch context and its cancellation discoverable
/// without covering the grid.
struct LibrarySelectionContextBar: View {
    let selectedCount: Int
    let onClearSelection: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            Text(Copy.selectedCount(selectedCount))
                .font(.subheadline.weight(.semibold))

            Spacer(minLength: Spacing.sm)

            Button(Copy.cancelMultiSelect, action: onClearSelection)
                .buttonStyle(.borderless)
                .accessibilityIdentifier("librarySelectionClear")
                .help(Copy.cancelMultiSelect)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(height: ContextWorkspaceHeader.Layout.height)
        .background(.bar)
        .overlay(alignment: .bottom) {
            Divider()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("librarySelectionContextBar")
    }
}
