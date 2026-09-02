import AppKit
import SwiftUI

struct NativePhotosToolbar: ToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let selectedCount: Int
    let isSelectionFavorited: Bool
    let isInDuplicatesMode: Bool
    let actions: NativePhotosToolbarActions
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    let onSearchSubmit: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some ToolbarContent {
        // Declare search first so AppKit preserves it before lower-frequency
        // actions when space is constrained. Its placement still pins it to
        // the trailing edge, matching Photos.
        ToolbarItem(id: "library.search", placement: .confirmationAction) {
            ToolbarSearchField(
                text: $searchText,
                isFocused: $isSearchFocused,
                onSubmit: onSearchSubmit
            )
        }

        PhotosToolbarGroupItem(id: "library.viewMode") {
            PhotosToolbarCluster {
                NativePhotosToolbarViewModeMenu(viewMode: $viewMode)
                    .photosToolbarClusterControl()
            }
        }

        if #available(macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: "library.zoomSeparator", placement: .primaryAction) {
                Color.clear.frame(width: Spacing.sm, height: 1).accessibilityHidden(true)
            }
        }

        PhotosToolbarGroupItem(id: "library.thumbnailZoom") {
            PhotosToolbarCluster {
                NativePhotosToolbarZoomControls(
                    thumbnailSize: thumbnailSize,
                    zoomIn: zoomIn,
                    zoomOut: zoomOut
                )
            }
        }

        if #available(macOS 26.0, *) {
            ToolbarSpacer(.fixed, placement: .primaryAction)
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: "library.browseSeparator", placement: .primaryAction) {
                Color.clear.frame(width: Spacing.sm, height: 1).accessibilityHidden(true)
            }
        }

        PhotosToolbarGroupItem(id: "library.browseActions") {
            PhotosToolbarCluster {
                NativePhotosToolbarFilterControl(
                    filterState: $filterState,
                    showingFilter: $showingFilter,
                    folders: folders,
                    tags: tags
                )
                .photosToolbarClusterControl()
                NativePhotosToolbarSortMenu(sortOption: $sortOption)
                    .photosToolbarClusterControl()
            }
        }

        if #available(macOS 26.0, *) {
            // Separate library presentation controls from actions that mutate
            // the current photo selection.
            ToolbarSpacer(.fixed, placement: .primaryAction)
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: "library.selectionSeparator", placement: .primaryAction) {
                Color.clear
                    .frame(width: Spacing.sm, height: 1)
                    .accessibilityHidden(true)
            }
        }

        // Keep selection actions in a stable position. They are disabled rather
        // than removed until a photo is selected, which avoids toolbar jumps
        // and makes the available workflow discoverable.
        NativePhotosToolbarSelectionControls(
            actions: actions,
            selectedCount: selectedCount,
            isSelectionFavorited: isSelectionFavorited,
            isInDuplicatesMode: isInDuplicatesMode
        )

        if #available(macOS 26.0, *) {
            // Prevent the destructive action and the search field from being
            // merged into one Liquid Glass background.
            ToolbarSpacer(.flexible, placement: .primaryAction)
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(id: "library.searchSeparator", placement: .primaryAction) {
                Color.clear
                    .frame(width: Spacing.sm, height: 1)
                    .accessibilityHidden(true)
            }
        }

    }
}

struct ToolbarSearchField: NSViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = ToolbarNativeSearchField()
        field.setAccessibilityIdentifier("libraryToolbarSearch")
        field.setAccessibilityLabel(Copy.search)
        field.setAccessibilityHelp(Copy.searchHelpSyntax)
        field.placeholderString = Copy.searchHint
        field.stringValue = text
        field.target = context.coordinator
        field.action = #selector(Coordinator.submit)
        field.delegate = context.coordinator
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let minimumWidth = field.widthAnchor.constraint(greaterThanOrEqualToConstant: ToolbarSearchWidthPolicy.minimum)
        let maximumWidth = field.widthAnchor.constraint(lessThanOrEqualToConstant: ToolbarSearchWidthPolicy.maximum)
        let idealWidth = field.widthAnchor.constraint(equalToConstant: ToolbarSearchWidthPolicy.ideal)
        idealWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([minimumWidth, maximumWidth, idealWidth])
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        field.placeholderString = Copy.searchHint
        field.setAccessibilityLabel(Copy.search)
        field.setAccessibilityHelp(Copy.searchHelpSyntax)
        if field.stringValue != text { field.stringValue = text }
        guard isFocused,
              field.window?.firstResponder !== field.currentEditor() else { return }
        // Toolbar views can be installed before their NSWindow is available.
        // Defer one run-loop turn, then move first responder through AppKit.
        DispatchQueue.main.async { [weak field] in
            guard let field, context.coordinator.parent.isFocused else { return }
            field.window?.makeFirstResponder(field)
        }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: ToolbarSearchField
        init(_ parent: ToolbarSearchField) { self.parent = parent }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            parent.text = field.stringValue
        }
        func controlTextDidBeginEditing(_ notification: Notification) {
            parent.isFocused = true
        }
        func controlTextDidEndEditing(_ notification: Notification) {
            parent.isFocused = false
        }
        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            guard commandSelector == #selector(NSResponder.cancelOperation(_:)),
                  let field = control as? NSSearchField else { return false }

            if !field.stringValue.isEmpty {
                field.stringValue = ""
                parent.text = ""
            } else {
                parent.isFocused = false
                field.window?.makeFirstResponder(nil)
            }
            return true
        }
        @objc func submit() { parent.onSubmit() }
    }
}

private final class ToolbarNativeSearchField: NSSearchField {
    override var intrinsicContentSize: NSSize {
        let inherited = super.intrinsicContentSize
        return NSSize(width: ToolbarSearchWidthPolicy.ideal, height: inherited.height)
    }
}

nonisolated enum ToolbarSearchWidthPolicy {
    static let minimum: CGFloat = 140
    static let ideal: CGFloat = 220
    static let maximum: CGFloat = 260
}
