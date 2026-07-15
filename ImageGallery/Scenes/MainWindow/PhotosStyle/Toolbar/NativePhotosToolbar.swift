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
    let isInDuplicatesMode: Bool
    let actions: NativePhotosToolbarActions
    @Binding var searchText: String
    let onSearchSubmit: () -> Void

    var body: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            NativePhotosToolbarViewModeMenu(viewMode: $viewMode)
            NativePhotosToolbarZoomControls(thumbnailSize: $thumbnailSize)
            NativePhotosToolbarFilterControl(
                filterState: $filterState,
                showingFilter: $showingFilter,
                folders: folders,
                tags: tags
            )
            NativePhotosToolbarSortMenu(sortOption: $sortOption)
        }

        // Keep selection actions in a stable position. They are disabled rather
        // than removed until a photo is selected, which avoids toolbar jumps
        // and makes the available workflow discoverable.
        ToolbarItemGroup(placement: .primaryAction) {
            NativePhotosToolbarSelectionControls(
                actions: actions,
                isEnabled: selectedCount > 0,
                isInDuplicatesMode: isInDuplicatesMode
            )
        }

        ToolbarItem(placement: .primaryAction) {
            ToolbarSearchField(text: $searchText, onSubmit: onSearchSubmit)
        }
    }
}

struct ToolbarSearchField: NSViewRepresentable {
    @Binding var text: String
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSearchField {
        let field = ToolbarNativeSearchField()
        field.placeholderString = Copy.searchHint
        field.stringValue = text
        field.target = context.coordinator
        field.action = #selector(Coordinator.submit)
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text { field.stringValue = text }
    }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var parent: ToolbarSearchField
        init(_ parent: ToolbarSearchField) { self.parent = parent }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            parent.text = field.stringValue
        }
        @objc func submit() { parent.onSubmit() }
    }
}

/// SwiftUI's toolbar host asks the wrapped AppKit view for an intrinsic size.
/// `NSSearchField` does not provide a stable width in this context, so keep the
/// bridge narrow and give only this toolbar control an explicit native size.
private final class ToolbarNativeSearchField: NSSearchField {
    override var intrinsicContentSize: NSSize {
        let inherited = super.intrinsicContentSize
        return NSSize(width: 250, height: inherited.height)
    }
}
