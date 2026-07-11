import SwiftUI

struct PhotosToolbarSearchItem: ToolbarContent {
    @Binding var searchText: String

    let actions: PhotosToolbarSearchActions

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            PhotosToolbarSearchField(
                searchText: $searchText,
                onSearchSubmit: actions.submit
            )
        }
    }
}
