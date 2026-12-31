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
                NativePhotosToolbarFilterControl(
                    filterState: $filterState, showingFilter: $showingFilter,
                    folders: folders, tags: tags, onCreateSmartFolder: onCreateSmartFolder
                )
                NativePhotosToolbarSortMenu(sortOption: $sortOption)
            }
        }

        if viewMode == .grid {
            PhotosToolbarGroupItem(id: "library.thumbnailZoom") {
                HStack(spacing: Spacing.xxs) {
                    Button(action: zoomOut) {
                        Image(systemName: "minus").photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl()
                    .accessibilityLabel(Copy.Accessibility.a11yToolbarZoomOut)
                    .accessibilityIdentifier("libraryToolbarZoomOut")
                    .help(Copy.Accessibility.a11yToolbarZoomOut)
                    .disabled(ThumbnailDensity.smaller(than: thumbnailSize) == nil)
                    ChromeSlider(
                        value: $thumbnailSize,
                        range: Double(ThumbnailSizingPolicy.minimum)...Double(ThumbnailSizingPolicy.maximum),
                        step: 1,
                        width: ToolbarIconStyle.zoomSliderWidth,
                        accessibilityLabel: Copy.Accessibility.a11yToolbarThumbnailSize,
                        accessibilityValue: "\(Int(thumbnailSize.rounded())) pt",
                        accessibilityIdentifier: "libraryThumbnailZoomSlider",
                        help: Copy.Accessibility.thumbnailDensityHelp,
                        pointerValue: { ThumbnailSizingPolicy.snapped($0) }
                    )
                    Button(action: zoomIn) {
                        Image(systemName: "plus").photosToolbarSymbol()
                    }
                    .photosToolbarButtonControl()
                    .accessibilityLabel(Copy.Accessibility.a11yToolbarZoomIn)
                    .accessibilityIdentifier("libraryToolbarZoomIn")
                    .help(Copy.Accessibility.a11yToolbarZoomIn)
                    .disabled(ThumbnailDensity.larger(than: thumbnailSize) == nil)
                }
            }
        }

    }
}

struct ToolbarSearchField: NSViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    @Binding var isComposing: Bool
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
        isComposing: Binding<Bool>,
        onSubmit: @escaping () -> Void,
        prompt: String = Copy.Navigation.searchHint,
        identifier: String = "libraryToolbarSearch",
        accessibilityLabel: String = Copy.Navigation.search,
        accessibilityHelp: String = Copy.Navigation.searchHelpSyntax,
        onCancelEmpty: @escaping () -> Void = {},
        onMoveSuggestion: @escaping (Int) -> Bool = { _ in false }
    ) {
        self._text = text
        self._isFocused = isFocused
        self._isComposing = isComposing
        self.onSubmit = onSubmit
        self.prompt = prompt
        self.identifier = identifier
        self.fieldAccessibilityLabel = accessibilityLabel
        self.fieldAccessibilityHelp = accessibilityHelp
        self.onCancelEmpty = onCancelEmpty
        self.onMoveSuggestion = onMoveSuggestion
    }

    private var attributedPrompt: NSAttributedString {
        NSAttributedString(string: prompt, attributes: [.foregroundColor: InkPalette.secondaryNSColor])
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
        field.textColor = InkPalette.primaryNSColor
        field.placeholderAttributedString = attributedPrompt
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
        context.coordinator.synchronize(field)
        field.setAccessibilityLabel(fieldAccessibilityLabel)
        field.setAccessibilityHelp(fieldAccessibilityHelp)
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

        // The field editor owns the marked range and selection until conversion ends.
        func synchronize(_ field: NSSearchField) {
            guard !parent.isComposing, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
            if field.placeholderAttributedString?.string != parent.prompt {
                field.placeholderAttributedString = parent.attributedPrompt
            }
            if field.stringValue != parent.text { field.stringValue = parent.text }
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            let editor = field.currentEditor() as? NSTextView
            let marked = editor?.hasMarkedText() == true
            if parent.isComposing != marked { parent.isComposing = marked }
            guard !marked else { return }
            let value = editor?.string ?? field.stringValue
            if parent.text != value { parent.text = value }
        }
        func controlTextDidBeginEditing(_ notification: Notification) {
            parent.isFocused = true
        }
        func controlTextDidEndEditing(_ notification: Notification) {
            if parent.isComposing {
                parent.isComposing = false
                if let field = notification.object as? NSSearchField { parent.text = field.stringValue }
            }
            parent.isFocused = false
        }
        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            guard !textView.hasMarkedText() else { return false }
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
