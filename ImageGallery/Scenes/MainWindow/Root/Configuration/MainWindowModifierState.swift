import SwiftUI

struct MainWindowModifierState {
    let selection: SelectionState
    let sidebarSelection: SidebarSelection?
    let filterState: FilterState
    let hasPurgedExpiredTrash: Binding<Bool>
}

extension MainWindowModifierState {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            selection: contentView.model.grid.selection,
            sidebarSelection: contentView.model.sidebarSelection,
            filterState: contentView.model.filterState,
            hasPurgedExpiredTrash: contentView.$hasPurgedExpiredTrash
        )
    }
}
