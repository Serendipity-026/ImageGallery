import SwiftUI

struct MainWindowModifierState {
    let selection: SelectionState
    let sidebarSelection: SidebarSelection?
    let filterState: FilterState
    let hasPurgedExpiredTrash: Binding<Bool>
}
