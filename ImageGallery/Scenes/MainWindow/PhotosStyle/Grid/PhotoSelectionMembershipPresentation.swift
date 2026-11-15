import Foundation

/// Shared membership language for batch Album and Tag controls.
/// A mixed selection always offers the forward action first: add the missing
/// members, then a second invocation removes the membership once it is common.
nonisolated enum PhotoSelectionMembershipState: Equatable {
    case none
    case some
    case all

    static func resolve(memberCount: Int, selectionCount: Int) -> Self {
        guard memberCount > 0 else { return .none }
        return memberCount == selectionCount ? .all : .some
    }

    var shouldContainAfterToggle: Bool {
        self != .all
    }
}
