import SwiftUI

/// Keep the native role and shortcut on the original Button.
extension View {
    func sheetPrimaryActionStyle() -> some View {
        buttonStyle(FormActionButtonStyle(emphasis: .commit))
    }

    func sheetSecondaryActionStyle() -> some View {
        buttonStyle(FormActionButtonStyle(emphasis: .primary))
    }

    func sheetDestructiveActionStyle() -> some View {
        buttonStyle(FormActionButtonStyle(emphasis: .replacement))
    }
}
