import AppKit
import SwiftUI

struct NativePhotosToolbar: CustomizableToolbarContent {
    @Binding var thumbnailSize: Double
    @Binding var sortOption: SortOption
    @Binding var viewMode: ViewMode
    @Binding var filterState: FilterState
    @Binding var showingFilter: Bool

    let folders: [Folder]
    let tags: [Tag]
    let onCreateSmartFolder: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void

    var body: some CustomizableToolbarContent {
        // View, filter, and sort describe the same collection and share one
        // system slot. Keeping them as three ToolbarItems added 72pt of slot
        // padding that made the library bar feel much wider than its controls.
        PhotosToolbarGroupItem(id: "library.browseControls") {
            PhotosToolbarCluster {
                NativePhotosToolbarViewModeMenu(viewMode: $viewMode)
                    .photosToolbarClusterControl()
                NativePhotosToolbarFilterControl(
                    filterState: $filterState, showingFilter: $showingFilter,
                    folders: folders, tags: tags, onCreateSmartFolder: onCreateSmartFolder
                )
                .accessibilityElement(children: .contain)
                .photosToolbarClusterControl()
                NativePhotosToolbarSortMenu(sortOption: $sortOption)
                    .photosToolbarClusterControl()
            }
        }

        PhotosToolbarGroupItem(id: "library.thumbnailZoom") {
            HStack(spacing: Spacing.xxs) {
            Button(action: zoomOut) {
                Image(systemName: "minus").photosToolbarSymbol()
            }
            .photosToolbarButtonControl().photosToolbarClusterControl()
            .accessibilityLabel(Copy.a11yToolbarZoomOut)
            .accessibilityIdentifier("libraryToolbarZoomOut")
            .help(Copy.a11yToolbarZoomOut)
            .disabled(viewMode != .grid || ThumbnailDensity.smaller(than: thumbnailSize) == nil)
            ChromeSlider(
                value: thumbnailSize,
                range: Double(ThumbnailSizingPolicy.minimum)...Double(ThumbnailSizingPolicy.maximum),
                step: 1,
                width: ToolbarIconStyle.zoomSliderWidth,
                accessibilityLabel: Copy.a11yToolbarThumbnailSize,
                accessibilityValue: "\(Int(thumbnailSize.rounded())) pt",
                accessibilityIdentifier: "libraryThumbnailZoomSlider",
                help: Copy.thumbnailDensityHelp
            ) { thumbnailSize = ThumbnailSizingPolicy.snapped($0) }
            .disabled(viewMode != .grid)
            Button(action: zoomIn) {
                Image(systemName: "plus").photosToolbarSymbol()
            }
            .photosToolbarButtonControl().photosToolbarClusterControl()
            .accessibilityLabel(Copy.a11yToolbarZoomIn)
            .accessibilityIdentifier("libraryToolbarZoomIn")
            .help(Copy.a11yToolbarZoomIn)
            .disabled(viewMode != .grid || ThumbnailDensity.larger(than: thumbnailSize) == nil)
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
    let onCancelEmpty: () -> Void
    let onMoveSuggestion: (Int) -> Bool

    init(
        text: Binding<String>,
        isFocused: Binding<Bool>,
        onSubmit: @escaping () -> Void,
        prompt: String = Copy.searchHint,
        identifier: String = "libraryToolbarSearch",
        accessibilityLabel: String = Copy.search,
        accessibilityHelp: String = Copy.searchHelpSyntax,
        onCancelEmpty: @escaping () -> Void = {},
        onMoveSuggestion: @escaping (Int) -> Bool = { _ in false }
    ) {
        self._text = text
        self._isFocused = isFocused
        self.onSubmit = onSubmit
        self.prompt = prompt
        self.identifier = identifier
        self.fieldAccessibilityLabel = accessibilityLabel
        self.fieldAccessibilityHelp = accessibilityHelp
        self.onCancelEmpty = onCancelEmpty
        self.onMoveSuggestion = onMoveSuggestion
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = ToolbarNativeSearchField()
        // The custom chrome supplies the only border; suppress AppKit's
        // accent-colored focus ring so the search field matches the toolbar.
        field.focusRingType = .none
        field.isBezeled = false
        // The borderless cell can paint its icon over the field editor.
        // The surrounding stack reserves independent slots for both controls.
        if let cell = field.cell as? NSSearchFieldCell {
            cell.searchButtonCell = nil
            cell.cancelButtonCell = nil
        }
        field.drawsBackground = false
        // Suggestions update from the delegate while typing. NSSearchField's
        // delayed search action otherwise submits and closes the panel after
        // a pause; only an explicit Return should invoke the action.
        field.sendsWholeSearchString = true
        field.setAccessibilityIdentifier(identifier)
        field.setAccessibilityLabel(fieldAccessibilityLabel)
        field.setAccessibilityHelp(fieldAccessibilityHelp)
        field.placeholderString = prompt
        field.stringValue = text
        field.delegate = context.coordinator
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let minimumWidth = field.widthAnchor.constraint(greaterThanOrEqualToConstant: ToolbarSearchWidthPolicy.minimum)
        minimumWidth.isActive = true
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        field.placeholderString = prompt
        field.setAccessibilityLabel(fieldAccessibilityLabel)
        field.setAccessibilityHelp(fieldAccessibilityHelp)
        if field.stringValue != text { field.stringValue = text }
        guard isFocused else { return }
        if let editor = field.currentEditor(), field.window?.firstResponder === editor { return }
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
            if commandSelector == #selector(NSResponder.moveDown(_:)) { return parent.onMoveSuggestion(1) }
            if commandSelector == #selector(NSResponder.moveUp(_:)) { return parent.onMoveSuggestion(-1) }
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onSubmit()
                return true
            }
            guard commandSelector == #selector(NSResponder.cancelOperation(_:)),
                  let field = control as? NSSearchField else { return false }

            if !field.stringValue.isEmpty {
                field.stringValue = ""
                parent.text = ""
            } else {
                parent.isFocused = false
                field.window?.makeFirstResponder(nil)
                parent.onCancelEmpty()
            }
            return true
        }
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
