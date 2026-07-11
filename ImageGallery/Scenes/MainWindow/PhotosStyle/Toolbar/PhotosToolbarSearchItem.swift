import SwiftUI

struct PhotosToolbarSearchItem: ToolbarContent {
    @Binding var searchText: String

    let onSearchSubmit: (String) -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            PhotosToolbarSearchField(
                searchText: $searchText,
                onSearchSubmit: onSearchSubmit
            )
        }
    }
}
