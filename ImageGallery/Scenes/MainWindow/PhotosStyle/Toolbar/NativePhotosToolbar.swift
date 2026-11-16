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
    let onCreateSmartFolder: () -> Void
    @Binding var searchText: String
    @Binding var isSearchFocused: Bool
    let onSearchSubmit: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some ToolbarContent {
        // Search stays prominent, but it deliberately yields width before the
        // browse controls disappear. This keeps the toolbar useful in a
        // compact window instead of turning into one oversized field plus an
        // overflow menu.
        // Search changes the current browsing scope; it is not a window-level
        // confirmation action. Keeping it in the normal primary-action lane
        // lets AppKit compress its low-resistance field before it overflows
        // navigation and collection controls in a narrow window.
        ToolbarItem(id: "library.search", placement: .primaryAction) {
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

        // Filtering and sorting describe the current collection. Keep them
        // closer to the view selector than density controls, which only apply
        // to the grid and are therefore lower-priority in a tight toolbar.
        PhotosToolbarGroupItem(id: "library.browseActions") {
            PhotosToolbarCluster {
                NativePhotosToolbarFilterControl(
                    filterState: $filterState,
                    showingFilter: $showingFilter,
                    folders: folders,
                    tags: tags,
                    onCreateSmartFolder: onCreateSmartFolder
                )
                .photosToolbarClusterControl()
                NativePhotosToolbarSortMenu(sortOption: $sortOption)
                    .photosToolbarClusterControl()
            }
        }

        // Thumbnail density does not affect the list. Omitting this
        // group outside Grid leaves room for collection navigation and avoids
        // presenting an irrelevant pair of controls.
        if viewMode == .grid {
            PhotosToolbarGroupItem(id: "library.thumbnailZoom") {
                PhotosToolbarCluster {
                    NativePhotosToolbarZoomControls(
                        thumbnailSize: thumbnailSize,
                        zoomIn: zoomIn,
                        zoomOut: zoomOut
                    )
                }
                // State the scope and current density so this magnifier group
                // is not mistaken for the Viewer's image zoom.
                .help(Copy.thumbnailDensityHelp)
                .accessibilityLabel(Copy.thumbnailDensityHelp)
                .accessibilityValue(ThumbnailDensity.nearest(to: thumbnailSize).label)
            }
        }

    }
}

struct ToolbarSearchField: NSViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    let onSubmit: () -> Void
    let prompt: String
    let identifier: String
    let fieldAccessibilityLabel: String
    let fieldAccessibilityHelp: String

    init(
        text: Binding<String>,
        isFocused: Binding<Bool>,
        onSubmit: @escaping () -> Void,
        prompt: String = Copy.searchHint,
        identifier: String = "libraryToolbarSearch",
        accessibilityLabel: String = Copy.search,
        accessibilityHelp: String = Copy.searchHelpSyntax
    ) {
        self._text = text
        self._isFocused = isFocused
        self.onSubmit = onSubmit
        self.prompt = prompt
        self.identifier = identifier
        self.fieldAccessibilityLabel = accessibilityLabel
        self.fieldAccessibilityHelp = accessibilityHelp
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = ToolbarNativeSearchField()
        field.setAccessibilityIdentifier(identifier)
        field.setAccessibilityLabel(fieldAccessibilityLabel)
        field.setAccessibilityHelp(fieldAccessibilityHelp)
        field.placeholderString = prompt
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
        field.placeholderString = prompt
        field.setAccessibilityLabel(fieldAccessibilityLabel)
        field.setAccessibilityHelp(fieldAccessibilityHelp)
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
    // A media browser needs enough room for queries, but the current scope
    // controls must remain reachable before the system starts overflowing
    // them. These values preserve a natural macOS search-field size while
    // freeing one compact control group in a medium-width window.
    static let minimum: CGFloat = 128
    static let ideal: CGFloat = 188
    static let maximum: CGFloat = 232
}
